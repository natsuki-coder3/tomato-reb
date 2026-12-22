use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::os::windows::{io::AsRawHandle, process::CommandExt};
use std::{
    process::{Child, Command, Stdio},
    sync::Mutex,
    time::Duration,
};
use tauri::{AppHandle, Manager, State, WebviewWindow};
use tokio::{
    io::{AsyncBufReadExt, AsyncWriteExt, BufReader},
    net::windows::named_pipe::ClientOptions,
};
use windows_sys::Win32::{
    Foundation::{CloseHandle, HANDLE, HWND},
    System::JobObjects::*,
    UI::WindowsAndMessaging::*,
};

#[derive(Default)]
pub struct Player(Mutex<Option<Session>>);

struct Session {
    child: Child,
    surface: usize,
    pipe: String,
    parent: usize,
    pip: bool,
    job: usize,
}

impl Session {
    fn close(mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
        unsafe {
            DestroyWindow(self.surface as HWND);
            CloseHandle(self.job as HANDLE);
        }
    }
}

fn attach_job(child: &Child) -> Option<usize> {
    unsafe {
        let job = CreateJobObjectW(std::ptr::null(), std::ptr::null());
        if job.is_null() {
            return None;
        }
        let mut info: JOBOBJECT_EXTENDED_LIMIT_INFORMATION = std::mem::zeroed();
        info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        let configured = SetInformationJobObject(
            job,
            JobObjectExtendedLimitInformation,
            &info as *const _ as *const _,
            std::mem::size_of_val(&info) as u32,
        );
        if configured == 0 || AssignProcessToJobObject(job, child.as_raw_handle() as HANDLE) == 0 {
            CloseHandle(job);
            return None;
        }
        Some(job as usize)
    }
}

impl Player {
    pub fn stop(&self) {
        if let Some(session) = self.0.lock().unwrap().take() {
            session.close();
        }
    }
    fn pipe(&self) -> Result<String, String> {
        let mut guard = self.0.lock().unwrap();
        let session = guard.as_mut().ok_or("Nenhum vídeo aberto.")?;
        if let Some(status) = session.child.try_wait().map_err(|e| e.to_string())? {
            return Err(format!("O mecanismo de vídeo encerrou ({status})."));
        }
        Ok(session.pipe.clone())
    }
}

#[derive(Deserialize)]
pub struct Region {
    x: i32,
    y: i32,
    width: i32,
    height: i32,
}

fn move_surface(hwnd: HWND, region: &Region) {
    unsafe {
        SetWindowPos(
            hwnd,
            HWND_TOP,
            region.x,
            region.y,
            region.width.max(1),
            region.height.max(1),
            SWP_NOACTIVATE | SWP_SHOWWINDOW,
        );
    }
}

pub fn validate_url(url: &str) -> Result<(), String> {
    let parsed = reqwest::Url::parse(url).map_err(|_| "URL de reprodução inválida.")?;
    if parsed.scheme() != "https"
        || parsed.host_str().is_none()
        || !parsed.username().is_empty()
        || parsed.password().is_some()
    {
        return Err("A fonte deve usar HTTPS.".into());
    }
    Ok(())
}

#[tauri::command]
pub fn player_open(
    window: WebviewWindow,
    app: AppHandle,
    player: State<'_, Player>,
    url: String,
    region: Region,
    position: f64,
    volume: f64,
    speed: f64,
    edition: Option<u32>,
) -> Result<(), String> {
    validate_url(&url)?;
    if !position.is_finite()
        || position < 0.0
        || !(0.0..=100.0).contains(&volume)
        || !(0.25..=3.0).contains(&speed)
    {
        return Err("Configuração de reprodução inválida.".into());
    }
    let binary = app
        .path()
        .resource_dir()
        .map_err(|e| e.to_string())?
        .join("resources/mpv.exe");
    let binary = if binary.is_file() {
        binary
    } else {
        std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("resources/mpv.exe")
    };
    if !binary.is_file() {
        return Err(
            "O mecanismo de vídeo mpv não foi instalado. Execute o script de compilação.".into(),
        );
    }
    player.stop();
    let parent = window.hwnd().map_err(|e| e.to_string())?.0 as HWND;
    let class: Vec<u16> = "STATIC\0".encode_utf16().collect();
    let surface = unsafe {
        CreateWindowExW(
            0,
            class.as_ptr(),
            std::ptr::null(),
            WS_CHILD | WS_VISIBLE | WS_CLIPCHILDREN,
            region.x,
            region.y,
            region.width.max(1),
            region.height.max(1),
            parent,
            std::ptr::null_mut(),
            std::ptr::null_mut(),
            std::ptr::null(),
        )
    };
    if surface.is_null() {
        return Err("Não foi possível criar a superfície de vídeo nativa.".into());
    }
    move_surface(surface, &region);
    let nonce = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let pipe = format!(r"\\.\pipe\yumeplayer-{}-{nonce}", std::process::id());
    let mut command = Command::new(binary);
    command
        .args([
            "--no-config",
            "--no-terminal",
            "--no-ytdl",
            "--idle=yes",
            "--keep-open=yes",
            "--hwdec=auto-safe",
            "--profile=fast",
            "--vo=gpu-next",
            "--gpu-api=d3d11",
            "--tls-verify=yes",
            "--network-timeout=30",
            "--osc=no",
            "--input-default-bindings=no",
            "--input-vo-keyboard=no",
        ])
        .arg(format!("--wid={}", surface as usize))
        .arg(format!("--input-ipc-server={pipe}"))
        .arg(format!("--start={position}"))
        .arg(format!("--volume={volume}"))
        .arg(format!("--speed={speed}"));
    if let Some(edition) = edition {
        command.arg(format!("--edition={edition}"));
    }
    // Diagnostic output is limited to the public demonstration stream.
    if url == "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8" {
        if let Some(log) = std::env::var_os("YUMEPLAYER_DEMO_LOG") {
            command.arg(format!("--log-file={}", log.to_string_lossy()));
        }
    }
    let child = command
        .arg("--")
        .arg(url)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .creation_flags(0x08000000)
        .spawn();
    match child {
        Ok(mut child) => {
            let Some(job) = attach_job(&child) else {
                let _ = child.kill();
                let _ = child.wait();
                unsafe {
                    DestroyWindow(surface);
                }
                return Err("Não foi possível preparar o processo de vídeo.".into());
            };
            *player.0.lock().unwrap() = Some(Session {
                child,
                surface: surface as usize,
                pipe,
                parent: parent as usize,
                pip: false,
                job,
            });
            Ok(())
        }
        Err(error) => {
            unsafe {
                DestroyWindow(surface);
            }
            Err(format!("Não foi possível iniciar o mpv: {error}"))
        }
    }
}

#[tauri::command]
pub fn player_layout(player: State<'_, Player>, region: Region) {
    if let Some(session) = player.0.lock().unwrap().as_ref() {
        if !session.pip {
            move_surface(session.surface as HWND, &region);
        }
    }
}

#[tauri::command]
pub fn player_visibility(player: State<'_, Player>, visible: bool) {
    if let Some(session) = player.0.lock().unwrap().as_ref() {
        if !session.pip {
            unsafe {
                ShowWindow(
                    session.surface as HWND,
                    if visible { SW_SHOWNA } else { SW_HIDE },
                );
            }
        }
    }
}

#[tauri::command]
pub fn player_pip(player: State<'_, Player>, enabled: bool, region: Region) -> Result<(), String> {
    let mut guard = player.0.lock().unwrap();
    let session = guard.as_mut().ok_or("Nenhum vídeo aberto.")?;
    let hwnd = session.surface as HWND;
    if session.pip == enabled {
        return Ok(());
    }
    unsafe {
        if enabled {
            SetParent(hwnd, std::ptr::null_mut());
            SetWindowLongPtrW(
                hwnd,
                GWL_STYLE,
                (WS_POPUP | WS_VISIBLE | WS_CLIPCHILDREN | WS_THICKFRAME | WS_CAPTION) as isize,
            );
            let name: Vec<u16> = "YumePlayer\0".encode_utf16().collect();
            SetWindowTextW(hwnd, name.as_ptr());
            SetWindowPos(
                hwnd,
                HWND_TOPMOST,
                80,
                80,
                480,
                300,
                SWP_SHOWWINDOW | SWP_FRAMECHANGED,
            );
        } else {
            SetWindowLongPtrW(
                hwnd,
                GWL_STYLE,
                (WS_CHILD | WS_VISIBLE | WS_CLIPCHILDREN) as isize,
            );
            SetParent(hwnd, session.parent as HWND);
            SetWindowPos(
                hwnd,
                HWND_TOP,
                region.x,
                region.y,
                region.width,
                region.height,
                SWP_SHOWWINDOW | SWP_FRAMECHANGED,
            );
        }
    }
    session.pip = enabled;
    Ok(())
}

#[tauri::command]
pub fn player_close(player: State<'_, Player>) {
    player.stop();
}

async fn ipc(pipe: &str, commands: Vec<Value>) -> Result<Vec<Value>, String> {
    tokio::time::timeout(Duration::from_secs(5), async {
        let client = ClientOptions::new()
            .open(pipe)
            .map_err(|_| "Aguardando o mecanismo de vídeo.".to_string())?;
        let (reader, mut writer) = tokio::io::split(client);
        let mut lines = BufReader::new(reader).lines();
        let mut values = vec![Value::Null; commands.len()];
        let mut pending = commands.len();
        let mut bytes = Vec::new();
        for (index, command) in commands.into_iter().enumerate() {
            serde_json::to_writer(&mut bytes, &json!({"command":command,"request_id":index}))
                .map_err(|e| e.to_string())?;
            bytes.push(b'\n');
        }
        writer
            .write_all(&bytes)
            .await
            .map_err(|_| "O player foi desconectado.".to_string())?;
        while pending > 0 {
            let line = lines
                .next_line()
                .await
                .map_err(|_| "O player foi desconectado.".to_string())?
                .ok_or("O player foi desconectado.")?;
            let Ok(message) = serde_json::from_str::<Value>(&line) else {
                continue;
            };
            let Some(index) = message["request_id"].as_u64() else {
                continue;
            };
            if let Some(value) = values.get_mut(index as usize) {
                if value.is_null() {
                    *value = message;
                    pending -= 1;
                }
            }
        }
        Ok(values)
    })
    .await
    .map_err(|_| "O player não respondeu.".to_string())?
}

#[derive(Serialize)]
pub struct Snapshot {
    position: f64,
    duration: f64,
    paused: bool,
    buffering: bool,
    ended: bool,
    idle: bool,
    tracks: Value,
    volume: f64,
    speed: f64,
    hwdec: Value,
    editions: Value,
    current_edition: Value,
}

#[tauri::command]
pub async fn player_status(player: State<'_, Player>) -> Result<Snapshot, String> {
    let pipe = player.pipe()?;
    let props = [
        "time-pos",
        "duration",
        "pause",
        "paused-for-cache",
        "eof-reached",
        "idle-active",
        "track-list",
        "volume",
        "speed",
        "hwdec-current",
        "edition-list",
        "current-edition",
    ];
    let values = ipc(
        &pipe,
        props.iter().map(|p| json!(["get_property", p])).collect(),
    )
    .await?;
    let data = |i: usize| &values[i]["data"];
    Ok(Snapshot {
        position: data(0).as_f64().unwrap_or(0.0),
        duration: data(1).as_f64().unwrap_or(0.0),
        paused: data(2).as_bool().unwrap_or(false),
        buffering: data(3).as_bool().unwrap_or(false),
        ended: data(4).as_bool().unwrap_or(false),
        idle: data(5).as_bool().unwrap_or(false),
        tracks: data(6).clone(),
        volume: data(7).as_f64().unwrap_or(100.0),
        speed: data(8).as_f64().unwrap_or(1.0),
        hwdec: data(9).clone(),
        editions: data(10).clone(),
        current_edition: data(11).clone(),
    })
}

#[tauri::command]
pub async fn player_control(
    player: State<'_, Player>,
    action: String,
    value: Option<f64>,
) -> Result<(), String> {
    let command = match action.as_str() {
        "pause" => json!(["cycle", "pause"]),
        "seek" => json!([
            "seek",
            value
                .filter(|n| n.is_finite() && *n >= 0.0)
                .ok_or("Posição inválida.")?,
            "absolute+exact"
        ]),
        "volume" => json!([
            "set_property",
            "volume",
            value
                .filter(|n| (0.0..=100.0).contains(n))
                .ok_or("Volume inválido.")?
        ]),
        "speed" => json!([
            "set_property",
            "speed",
            value
                .filter(|n| (0.25..=3.0).contains(n))
                .ok_or("Velocidade inválida.")?
        ]),
        "audio" | "subtitle" | "quality" => json!([
            "set_property",
            match action.as_str() {
                "audio" => "aid",
                "subtitle" => "sid",
                _ => "vid",
            },
            value
                .filter(|n| n.is_finite() && *n >= 0.0 && n.fract() == 0.0)
                .map(|n| if n == 0.0 {
                    json!("no")
                } else {
                    json!(n as i64)
                })
                .ok_or("Faixa inválida.")?
        ]),
        _ => return Err("Controle desconhecido.".into()),
    };
    let result = ipc(&player.pipe()?, vec![command]).await?;
    if result[0]["error"] != "success" {
        return Err("O controle não está disponível neste vídeo.".into());
    }
    Ok(())
}
