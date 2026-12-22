#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod cast;
mod catalog;
mod player;

use tauri::Manager;

fn main() {
    tauri::Builder::default()
        .manage(catalog::Catalog::new())
        .manage(player::Player::default())
        .manage(cast::Cast::default())
        .setup(|app| {
            if let Some(window) = app.get_webview_window("main") {
                if let (Ok(Some(monitor)), Ok(size)) =
                    (window.current_monitor(), window.outer_size())
                {
                    let work_area = monitor.work_area();
                    if size.width > work_area.size.width || size.height > work_area.size.height {
                        window.maximize()?;
                    }
                }
            }
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            catalog::home,
            catalog::search,
            catalog::series,
            catalog::episode,
            player::player_open,
            player::player_layout,
            player::player_visibility,
            player::player_pip,
            player::player_close,
            player::player_status,
            player::player_control,
            cast::cast_discover,
            cast::cast_start,
            cast::cast_control,
            cast::cast_status
        ])
        .on_window_event(|window, event| {
            if matches!(event, tauri::WindowEvent::Destroyed) {
                window.state::<player::Player>().stop();
            }
        })
        .run(tauri::generate_context!())
        .expect("YumePlayer Desktop");
}
