//! eXoDOS Toolkit — Pure Native Rust Desktop App (Windows & Cross-Platform)
//! Styled to match the native macOS SwiftUI app with zero Tauri/WebView dependencies.

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod ansi_renderer;
mod catalog;
mod model;
mod theme;
mod ui_main;
mod ui_modals;
mod vga_font;

use eframe::egui;
use model::PackModel;

struct ExoDOSToolkitApp {
    model: PackModel,
}

impl ExoDOSToolkitApp {
    fn new(cc: &eframe::CreationContext<'_>) -> Self {
        theme::apply_macos_theme(&cc.egui_ctx);
        Self {
            model: PackModel::new(),
        }
    }
}

impl eframe::App for ExoDOSToolkitApp {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        self.model.poll_background_events(ctx);
        ui_main::draw_top_toolbar(ctx, &mut self.model);
        ui_main::draw_sidebar(ctx, &mut self.model);
        ui_main::draw_detail_pane(ctx, &mut self.model);
        ui_modals::draw_modals(ctx, &mut self.model);
    }

    fn on_exit(&mut self, _gl: Option<&eframe::glow::Context>) {
        self.model.cancel_build();
        self.model.save_settings();
    }
}

fn main() -> eframe::Result<()> {
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_title("eXoDOS Toolkit")
            .with_inner_size([1160.0, 780.0])
            .with_min_inner_size([960.0, 640.0]),
        ..Default::default()
    };

    eframe::run_native(
        "eXoDOS Toolkit",
        options,
        Box::new(|cc| Ok(Box::new(ExoDOSToolkitApp::new(cc)))),
    )
}
