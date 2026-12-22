use reqwest::{Client, Url};
use serde::Serialize;
use std::{collections::HashMap, net::IpAddr, sync::Mutex, time::Duration};
use tokio::{
    net::UdpSocket,
    time::{timeout, Instant},
};

#[derive(Clone, Serialize)]
pub struct Device {
    id: String,
    name: String,
    #[serde(skip)]
    control: Url,
    #[serde(skip)]
    service: String,
}

#[derive(Default)]
pub struct Cast(Mutex<HashMap<String, Device>>);

fn client() -> Client {
    Client::builder()
        .timeout(Duration::from_secs(5))
        .redirect(reqwest::redirect::Policy::none())
        .build()
        .unwrap()
}

fn device_url(raw: &str, peer: IpAddr) -> Option<Url> {
    let IpAddr::V4(peer) = peer else {
        return None;
    };
    if !peer.is_private() && !peer.is_link_local() {
        return None;
    }
    let url = Url::parse(raw).ok()?;
    if url.scheme() != "http"
        || url.host_str()?.parse::<std::net::Ipv4Addr>().ok()? != peer
        || !url.username().is_empty()
        || url.password().is_some()
    {
        return None;
    }
    Some(url)
}

async fn describe(client: &Client, location: Url, peer: IpAddr) -> Option<Device> {
    let response = client
        .get(location.clone())
        .send()
        .await
        .ok()?
        .error_for_status()
        .ok()?;
    let xml = response.text().await.ok()?;
    if xml.len() > 512_000 {
        return None;
    }
    let doc = roxmltree::Document::parse(&xml).ok()?;
    let service_node = doc.descendants().find(|node| {
        node.has_tag_name("service")
            && node.children().any(|child| {
                child.has_tag_name("serviceType")
                    && child
                        .text()
                        .is_some_and(|s| s.starts_with("urn:schemas-upnp-org:service:AVTransport:"))
            })
    })?;
    let field = |name: &str| {
        service_node
            .children()
            .find(|n| n.has_tag_name(name))
            .and_then(|n| n.text())
    };
    let service = field("serviceType")?.to_string();
    let control = location.join(field("controlURL")?).ok()?;
    device_url(control.as_str(), peer)?;
    let name = doc
        .descendants()
        .find(|node| node.has_tag_name("friendlyName"))
        .and_then(|n| n.text())
        .unwrap_or("Dispositivo DLNA")
        .to_string();
    Some(Device {
        id: control.to_string(),
        name,
        control,
        service,
    })
}

#[tauri::command]
pub async fn cast_discover(state: tauri::State<'_, Cast>) -> Result<Vec<Device>, String> {
    let socket = UdpSocket::bind("0.0.0.0:0")
        .await
        .map_err(|_| "Não foi possível abrir a descoberta na rede local.")?;
    let message = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n\r\n";
    socket
        .send_to(message.as_bytes(), "239.255.255.250:1900")
        .await
        .map_err(|_| "A rede local não está disponível.")?;
    let deadline = Instant::now() + Duration::from_secs(3);
    let mut buffer = [0u8; 8192];
    let mut locations = HashMap::new();
    while let Ok(Ok((len, peer))) = timeout(
        deadline.saturating_duration_since(Instant::now()),
        socket.recv_from(&mut buffer),
    )
    .await
    {
        if let Ok(raw) = std::str::from_utf8(&buffer[..len]) {
            for line in raw.lines() {
                if let Some((key, value)) = line.split_once(':') {
                    if key.eq_ignore_ascii_case("location") {
                        if let Some(url) = device_url(value.trim(), peer.ip()) {
                            locations.insert(url, peer.ip());
                        }
                    }
                }
            }
        }
        if locations.len() >= 20 {
            break;
        }
    }
    let http = client();
    let mut devices = HashMap::new();
    for (location, peer) in locations {
        if let Some(device) = describe(&http, location, peer).await {
            devices.insert(device.id.clone(), device);
        }
    }
    let result = devices.values().cloned().collect();
    *state.0.lock().unwrap() = devices;
    Ok(result)
}

fn xml_escape(value: &str) -> String {
    value
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&apos;")
}

async fn soap(device: &Device, action: &str, params: &str) -> Result<String, String> {
    let service = &device.service;
    let body = format!(
        r#"<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body><u:{action} xmlns:u="{service}"><InstanceID>0</InstanceID>{params}</u:{action}></s:Body></s:Envelope>"#
    );
    let response = client()
        .post(device.control.clone())
        .header("Content-Type", "text/xml; charset=utf-8")
        .header("SOAPAction", format!("\"{service}#{action}\""))
        .body(body)
        .send()
        .await
        .map_err(|_| "O dispositivo não respondeu.")?;
    if !response.status().is_success() {
        return Err(format!(
            "O dispositivo recusou {action} (HTTP {}).",
            response.status().as_u16()
        ));
    }
    response
        .text()
        .await
        .map_err(|_| "Resposta inválida do dispositivo.".into())
}

fn device(state: &Cast, id: &str) -> Result<Device, String> {
    state
        .0
        .lock()
        .unwrap()
        .get(id)
        .cloned()
        .ok_or("Dispositivo não encontrado. Busque novamente.".into())
}

#[tauri::command]
pub async fn cast_start(
    state: tauri::State<'_, Cast>,
    id: String,
    url: String,
) -> Result<(), String> {
    crate::player::validate_url(&url)?;
    let device = device(&state, &id)?;
    soap(
        &device,
        "SetAVTransportURI",
        &format!(
            "<CurrentURI>{}</CurrentURI><CurrentURIMetaData></CurrentURIMetaData>",
            xml_escape(&url)
        ),
    )
    .await?;
    soap(&device, "Play", "<Speed>1</Speed>").await?;
    Ok(())
}

#[tauri::command]
pub async fn cast_control(
    state: tauri::State<'_, Cast>,
    id: String,
    action: String,
    position: Option<u32>,
) -> Result<(), String> {
    let device = device(&state, &id)?;
    match action.as_str() {
        "play" => soap(&device, "Play", "<Speed>1</Speed>").await?,
        "pause" => soap(&device, "Pause", "").await?,
        "stop" => soap(&device, "Stop", "").await?,
        "seek" => {
            let value = position.ok_or("Posição inválida.")?;
            soap(
                &device,
                "Seek",
                &format!(
                    "<Unit>REL_TIME</Unit><Target>{:02}:{:02}:{:02}</Target>",
                    value / 3600,
                    value / 60 % 60,
                    value % 60
                ),
            )
            .await?
        }
        _ => return Err("Controle remoto inválido.".into()),
    };
    Ok(())
}

#[derive(Serialize)]
pub struct RemoteStatus {
    state: String,
    position: Option<f64>,
    duration: Option<f64>,
}

fn transport_time(value: &str) -> Option<f64> {
    let mut parts = value.split(':');
    let hours: f64 = parts.next()?.parse().ok()?;
    let minutes: f64 = parts.next()?.parse().ok()?;
    let seconds: f64 = parts.next()?.parse().ok()?;
    let total = hours * 3600.0 + minutes * 60.0 + seconds;
    (parts.next().is_none() && total.is_finite() && total >= 0.0).then_some(total)
}

fn element(xml: &str, name: &str) -> Option<String> {
    let doc = roxmltree::Document::parse(xml).ok()?;
    doc.descendants()
        .find(|node| node.has_tag_name(name))?
        .text()
        .map(str::to_string)
}

#[tauri::command]
pub async fn cast_status(
    state: tauri::State<'_, Cast>,
    id: String,
) -> Result<RemoteStatus, String> {
    let device = device(&state, &id)?;
    let transport = soap(&device, "GetTransportInfo", "").await?;
    let state = element(&transport, "CurrentTransportState")
        .ok_or("Estado de reprodução remoto inválido.")?;
    let position = soap(&device, "GetPositionInfo", "").await.ok();
    Ok(RemoteStatus {
        state,
        position: position
            .as_deref()
            .and_then(|xml| element(xml, "RelTime"))
            .and_then(|value| transport_time(&value)),
        duration: position
            .as_deref()
            .and_then(|xml| element(xml, "TrackDuration"))
            .and_then(|value| transport_time(&value)),
    })
}
