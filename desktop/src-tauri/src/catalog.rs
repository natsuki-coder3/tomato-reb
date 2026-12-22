use reqwest::{Client, Url};
use serde_json::Value;
use std::time::Duration;

pub struct Catalog(Client);

impl Catalog {
    pub fn new() -> Self {
        Self(
            Client::builder()
                .timeout(Duration::from_secs(30))
                .redirect(reqwest::redirect::Policy::none())
                .build()
                .expect("HTTP client"),
        )
    }

    async fn get(&self, path: &str, params: &[(&str, String)]) -> Result<Value, String> {
        let mut url = Url::parse("https://api.animefire.one/").unwrap();
        url.path_segments_mut()
            .unwrap()
            .pop_if_empty()
            .extend(path.split('/'));
        url.query_pairs_mut()
            .extend_pairs(params.iter().map(|(key, value)| (*key, value)));
        let response = self
            .0
            .get(url)
            .send()
            .await
            .map_err(|_| "Não foi possível conectar ao catálogo.".to_string())?;
        if !response.status().is_success() {
            return Err(format!(
                "O catálogo respondeu com HTTP {}.",
                response.status().as_u16()
            ));
        }
        response
            .json()
            .await
            .map_err(|_| "Resposta inválida do catálogo.".into())
    }
}

fn validate_id(id: &str) -> Result<(), String> {
    if id.is_empty()
        || id.len() > 120
        || !id
            .bytes()
            .all(|byte| byte.is_ascii_alphanumeric() || byte == b'-' || byte == b'_')
    {
        return Err("Identificador inválido.".into());
    }
    Ok(())
}

#[tauri::command]
pub async fn home(client: tauri::State<'_, Catalog>) -> Result<Value, String> {
    client.get("home", &[]).await
}

#[tauri::command]
pub async fn search(
    client: tauri::State<'_, Catalog>,
    query: String,
    genre: Option<String>,
    page: u32,
) -> Result<Value, String> {
    let query = query.trim();
    let mut params = vec![];
    if !query.is_empty() {
        params.push((
            "q",
            if query.eq_ignore_ascii_case("tqq") {
                "Quintessential".into()
            } else {
                query.into()
            },
        ));
    }
    if let Some(genre) = genre.filter(|g| !g.is_empty()) {
        params.push(("genre", genre));
    }
    if page > 1 {
        params.push(("page", page.to_string()));
    }
    client
        .get(
            if query.is_empty() {
                "animes"
            } else {
                "animes/pesquisar"
            },
            &params,
        )
        .await
}

#[tauri::command]
pub async fn series(client: tauri::State<'_, Catalog>, id: String) -> Result<Value, String> {
    validate_id(&id)?;
    client.get(&format!("anime/{id}"), &[]).await
}

#[tauri::command]
pub async fn episode(client: tauri::State<'_, Catalog>, id: String) -> Result<Value, String> {
    validate_id(&id)?;
    client.get(&format!("episode/{id}"), &[]).await
}
