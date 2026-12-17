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
    let wgpu_options = eframe::egui_wgpu::WgpuConfiguration {
        wgpu_setup: eframe::egui_wgpu::WgpuSetup::CreateNew(
            eframe::egui_wgpu::WgpuSetupCreateNew {
                native_adapter_selector: Some(std::sync::Arc::new(|adapters, surface| {
                    use eframe::wgpu::DeviceType;
                    let rank = |dt: DeviceType| match dt {
                        DeviceType::DiscreteGpu => 0,
                        DeviceType::IntegratedGpu => 1,
                        DeviceType::VirtualGpu => 2,
                        DeviceType::Cpu => 3,
                        DeviceType::Other => 4,
                    };
                    let summary: Vec<String> = adapters
                        .iter()
                        .map(|a| {
                            let info = a.get_info();
                            let sup = surface.is_none_or(|s| a.is_surface_supported(s));
                            format!(
                                "{} ({:?}, {:?}, surface_ok={})",
                                info.name, info.backend, info.device_type, sup
                            )
                        })
                        .collect();
                    adapters
                        .iter()
                        .filter(|a| surface.is_none_or(|s| a.is_surface_supported(s)))
                        .min_by_key(|a| rank(a.get_info().device_type))
                        .cloned()
                        .ok_or_else(|| format!("No suitable wgpu adapter found. Enumerated: {:?}", summary))
                })),
                ..Default::default()
            },
        ),
        ..Default::default()
    };

    let options = eframe::NativeOptions {
        renderer: eframe::Renderer::Wgpu,
        wgpu_options,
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
