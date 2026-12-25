//! Modal sheets matching macOS `SetupWizardView.swift`, `SettingsView`, and `AnsiPreviewSheet`.

use crate::catalog::{
    AiAnsiLayout, AiAnsiProvider, AiAnsiTitleStyle, AudioMode, DosBase, HostTools,
    ReadmePreviewStyle, SingleGameLaunchMode, TargetCore,
};
use crate::model::{PackModel, PreviewTab};
use crate::theme::{self, mac_card, prominent_button, segmented_three};
use crate::ui_main::pick_dos_boot_media;
use eframe::egui::{self, Color32, CornerRadius, Frame, Margin, RichText, ScrollArea, Stroke, Vec2};

pub fn draw_modals(ctx: &egui::Context, model: &mut PackModel) {
    draw_setup_wizard_modal(ctx, model);
    draw_settings_modal(ctx, model);
    draw_full_preview_modal(ctx, model);
}

fn draw_setup_wizard_modal(ctx: &egui::Context, model: &mut PackModel) {
    if !model.show_wizard {
        return;
    }
    let mut open = true;
    let steps = [
        "1. Prerequisites",
        "2. Target Hardware",
        "3. DOS Boot OS",
        "4. Folders",
        "5. Settings & Ready",
    ];

    if ctx.input(|i| i.key_pressed(egui::Key::Escape)) {
        model.show_wizard = false;
        return;
    }

    egui::Window::new("Setup Wizard — Configure eXoDOS Toolkit")
        .open(&mut open)
        .collapsible(false)
        .resizable(false)
        .constrain(true)
        .anchor(egui::Align2::CENTER_CENTER, Vec2::ZERO)
        .fixed_size(Vec2::new(760.0, 520.0))
        .show(ctx, |ui| {
            ui.horizontal_top(|ui| {
                // Left step rail
                Frame::NONE
                    .fill(theme::BG_BAR)
                    .corner_radius(CornerRadius::same(8))
                    .inner_margin(Margin::same(12))
                    .show(ui, |ui| {
                        ui.vertical(|ui| {
                            ui.set_width(195.0);
                            ui.set_min_height(460.0);
                            ui.label(RichText::new("Setup Wizard").size(15.0).strong());
                            ui.label(
                                RichText::new("Configure eXoDOS Toolkit")
                                    .size(11.5)
                                    .color(theme::TEXT_SECONDARY),
                            );
                            ui.add_space(10.0);

                            for (idx, title) in steps.iter().enumerate() {
                                let active = model.wizard_step == idx;
                                let fill = if active {
                                    theme::ACCENT_FILL
                                } else {
                                    Color32::TRANSPARENT
                                };
                                let txt_col = if active {
                                    theme::TEXT_PRIMARY
                                } else {
                                    theme::TEXT_SECONDARY
                                };
                                if ui
                                    .add(
                                        egui::Button::new(RichText::new(*title).size(12.5).color(txt_col))
                                            .fill(fill)
                                            .stroke(Stroke::NONE)
                                            .corner_radius(CornerRadius::same(6))
                                            .min_size(Vec2::new(180.0, 28.0)),
                                    )
                                    .clicked()
                                {
                                    model.wizard_step = idx;
                                }
                            }

                            ui.add_space(120.0);
                            Frame::NONE
                                .fill(theme::BG_CONTROL)
                                .corner_radius(CornerRadius::same(8))
                                .inner_margin(Margin::same(10))
                                .show(ui, |ui| {
                                    ui.vertical(|ui| {
                                        ui.set_width(175.0);
                                        ui.label(
                                            RichText::new("Current profile")
                                                .size(10.5)
                                                .strong()
                                                .color(theme::TEXT_SECONDARY),
                                        );
                                        ui.label(
                                            RichText::new(format!(
                                                "{} · {}",
                                                model.settings.target_core.short_label(),
                                                model.settings.dos_base.short_label()
                                            ))
                                            .size(11.5),
                                        );
                                        ui.label(
                                            RichText::new(format!(
                                                "{} · {}% free",
                                                model.settings.audio_mode.short_label(),
                                                model.settings.save_buffer_percent
                                            ))
                                            .size(10.5)
                                            .color(theme::TEXT_SECONDARY),
                                        );
                                    });
                                });
                        });
                    });

                ui.add_space(10.0);

                // Right step content
                ui.vertical(|ui| {
                    ui.set_width(515.0);
                    ui.set_max_width(515.0);
                    ui.set_min_height(460.0);
                    ScrollArea::vertical().max_height(415.0).show(ui, |ui| {
                        match model.wizard_step {
                            0 => {
                                ui.label(RichText::new("Step 1: Disk-Imaging Prerequisites").size(16.0).strong());
                                ui.label(
                                    RichText::new("eXoDOS Toolkit uses Python 3.12, mtools, and QEMU to build bootable DOS VHD images for MiSTer FPGA and retro PCs.")
                                        .size(12.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                                ui.add_space(10.0);
                                mac_card(ui, |ui| {
                                    let tools_ok = !model.needs_tool_setup();
                                    let (ic, col, head) = if tools_ok {
                                        ("✓", theme::GREEN, "All required disk-imaging tools are ready!")
                                    } else {
                                        ("!", theme::ORANGE, "Disk-imaging tools missing")
                                    };
                                    ui.horizontal(|ui| {
                                        ui.label(RichText::new(ic).size(18.0).strong().color(col));
                                        ui.label(RichText::new(head).size(13.5).strong());
                                    });
                                    if let Some(t) = model.preflight.iter().find(|p| p.id == "tools") {
                                        ui.label(RichText::new(&t.detail).size(12.0).color(theme::TEXT_SECONDARY));
                                    }
                                    ui.add_space(6.0);
                                    if ui.button("Re-check Tools").clicked() {
                                        model.refresh_environment();
                                    }
                                });
                            }
                            1 => {
                                ui.label(RichText::new("Step 2: Choose Target Hardware or FPGA Core").size(16.0).strong());
                                ui.label(
                                    RichText::new("Choose where your bootable DOS VHD packs will run.")
                                        .size(12.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                                ui.add_space(8.0);
                                for core in TargetCore::ALL {
                                    let sel = model.settings.target_core == core;
                                    let stroke = if sel {
                                        Stroke::new(1.5_f32, theme::ACCENT)
                                    } else {
                                        Stroke::new(1.0_f32, theme::BORDER_SUBTLE)
                                    };
                                    Frame::NONE
                                        .fill(if sel { theme::ACCENT_FILL } else { theme::BG_CONTROL })
                                        .stroke(stroke)
                                        .corner_radius(CornerRadius::same(8))
                                        .inner_margin(Margin::same(10))
                                        .show(ui, |ui| {
                                            ui.set_width(ui.available_width());
                                            if ui.radio_value(&mut model.settings.target_core, core, RichText::new(core.title()).strong()).changed() {
                                                if !core.supports_386_memory_managers() {
                                                    model.settings.include_qemm = false;
                                                }
                                                model.save_settings();
                                            }
                                            ui.label(RichText::new(core.subtitle()).size(11.5).color(theme::TEXT_SECONDARY));
                                        });
                                    ui.add_space(4.0);
                                }
                            }
                            2 => {
                                ui.label(RichText::new("Step 3: Choose DOS Boot OS").size(16.0).strong());
                                ui.label(
                                    RichText::new("Start immediately with FreeDOS (built-in) or use your own MS-DOS 7.1 / 6.22 boot disks.")
                                        .size(12.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                                ui.add_space(8.0);
                                for base in DosBase::ALL {
                                    let sel = model.settings.dos_base == base;
                                    Frame::NONE
                                        .fill(if sel { theme::ACCENT_FILL } else { theme::BG_CONTROL })
                                        .stroke(Stroke::new(1.0_f32, if sel { theme::ACCENT } else { theme::BORDER_SUBTLE }))
                                        .corner_radius(CornerRadius::same(8))
                                        .inner_margin(Margin::same(10))
                                        .show(ui, |ui| {
                                            ui.set_width(ui.available_width());
                                            if ui.radio_value(&mut model.settings.dos_base, base, RichText::new(base.menu_title()).strong()).changed() {
                                                model.save_settings();
                                                model.refresh_environment();
                                            }
                                            ui.label(RichText::new(base.note()).size(11.5).color(theme::TEXT_SECONDARY));
                                        });
                                    ui.add_space(4.0);
                                }
                                if model.settings.dos_base != DosBase::FreeDos {
                                    ui.add_space(6.0);
                                    if ui.button("Choose DOS Boot Disk(s)…").clicked() {
                                        pick_dos_boot_media(model);
                                    }
                                }
                            }
                            3 => {
                                ui.label(RichText::new("Step 4: Collection & Pack Output Folders").size(16.0).strong());
                                ui.label(
                                    RichText::new("Point to your eXoDOS v6 and/or eXoWin3x folders and pick where finished VHD packs should be saved.")
                                        .size(12.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                                ui.add_space(10.0);
                                mac_card(ui, |ui| {
                                    ui.label(RichText::new("eXoDOS v6 Folder").strong());
                                    ui.horizontal(|ui| {
                                        ui.add(egui::TextEdit::singleline(&mut model.settings.collection).desired_width(360.0));
                                        if ui.button("Choose…").clicked() {
                                            if let Some(dir) = rfd::FileDialog::new().pick_folder() {
                                                model.settings.collection =
                                                    HostTools::normalize_collection_root(&dir.to_string_lossy());
                                                model.save_settings();
                                                model.refresh_environment();
                                            }
                                        }
                                    });
                                    ui.add_space(10.0);
                                    ui.label(RichText::new("eXoWin3x Folder (Optional)").strong());
                                    ui.horizontal(|ui| {
                                        ui.add(egui::TextEdit::singleline(&mut model.settings.win3x_collection).desired_width(360.0));
                                        if ui.button("Choose…").clicked() {
                                            if let Some(dir) = rfd::FileDialog::new().pick_folder() {
                                                model.settings.win3x_collection =
                                                    HostTools::normalize_win3x_collection_root(&dir.to_string_lossy());
                                                model.save_settings();
                                                model.refresh_environment();
                                            }
                                        }
                                    });
                                    ui.add_space(10.0);
                                    ui.label(RichText::new("Save Packs To").strong());
                                    ui.horizontal(|ui| {
                                        ui.add(egui::TextEdit::singleline(&mut model.settings.output).desired_width(360.0));
                                        if ui.button("Choose…").clicked() {
                                            if let Some(dir) = rfd::FileDialog::new().pick_folder() {
                                                model.settings.output = dir.to_string_lossy().to_string();
                                                model.save_settings();
                                            }
                                        }
                                    });
                                });
                            }
                            _ => {
                                ui.label(RichText::new("Step 5: Defaults & Ready").size(16.0).strong());
                                ui.add_space(8.0);
                                mac_card(ui, |ui| {
                                    ui.horizontal(|ui| {
                                        ui.label("Audio:");
                                        for mode in AudioMode::ALL {
                                            if ui.radio_value(&mut model.settings.audio_mode, mode, mode.short_label()).changed() {
                                                model.save_settings();
                                            }
                                        }
                                    });
                                    ui.add(
                                        egui::Slider::new(&mut model.settings.save_buffer_percent, 5..=30)
                                            .text("% Free space buffer"),
                                    );
                                    ui.checkbox(&mut model.settings.generate_readme_ans, "Generate MyMenu README.ANS ANSI art pages");
                                    ui.checkbox(&mut model.settings.mymenu_fullscreen_ansi, "Enable Fullscreen 80x25 ANSI Showcase in MyMenu");
                                });
                            }
                        }
                    });

                    ui.separator();
                    ui.horizontal(|ui| {
                        if ui.button("Close").clicked() {
                            model.show_wizard = false;
                        }
                        if model.wizard_step > 0 && ui.button("Back").clicked() {
                            model.wizard_step -= 1;
                        }
                        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                            if model.wizard_step < steps.len() - 1 {
                                if prominent_button(ui, "Next", true).clicked() {
                                    model.wizard_step += 1;
                                }
                            } else if prominent_button(ui, "Finish Setup", true).clicked() {
                                model.settings.has_completed_wizard = true;
                                model.save_settings();
                                model.refresh_environment();
                                model.show_wizard = false;
                            }
                        });
                    });
                });
            });
        });

    if !open {
        model.show_wizard = false;
    }
}

fn draw_settings_modal(ctx: &egui::Context, model: &mut PackModel) {
    if !model.show_settings {
        return;
    }
    let mut open = true;
    let mut changed = false;
    let mut refresh = false;
    let mut reload_cat = false;

    egui::Window::new("Settings — eXoDOS Toolkit")
        .open(&mut open)
        .collapsible(false)
        .resizable(true)
        .anchor(egui::Align2::CENTER_CENTER, Vec2::ZERO)
        .default_size(Vec2::new(620.0, 620.0))
        .show(ctx, |ui| {
            ScrollArea::vertical().show(ui, |ui| {
                ui.spacing_mut().item_spacing.y = 12.0;

                // 1. Target & Pack Defaults
                mac_card(ui, |ui| {
                    ui.label(RichText::new("Target & Pack Defaults").size(14.0).strong());
                    ui.add_space(4.0);
                    egui::Grid::new("settings_defaults_grid")
                        .num_columns(2)
                        .spacing(Vec2::new(12.0, 8.0))
                        .show(ui, |ui| {
                            ui.label(RichText::new("Target hardware").color(theme::TEXT_SECONDARY));
                            egui::ComboBox::from_id_salt("set_target")
                                .selected_text(model.settings.target_core.title())
                                .width(320.0)
                                .show_ui(ui, |ui| {
                                    for c in TargetCore::ALL {
                                        if ui.selectable_value(&mut model.settings.target_core, c, c.title()).changed() {
                                            changed = true;
                                        }
                                    }
                                });
                            ui.end_row();

                            ui.label(RichText::new("Default audio").color(theme::TEXT_SECONDARY));
                            egui::ComboBox::from_id_salt("set_audio")
                                .selected_text(model.settings.audio_mode.title())
                                .width(320.0)
                                .show_ui(ui, |ui| {
                                    for m in AudioMode::ALL {
                                        if ui.selectable_value(&mut model.settings.audio_mode, m, m.title()).changed() {
                                            changed = true;
                                        }
                                    }
                                });
                            ui.end_row();

                            ui.label(RichText::new("Single-game boot").color(theme::TEXT_SECONDARY));
                            egui::ComboBox::from_id_salt("set_single")
                                .selected_text(model.settings.single_game_launch_mode.title())
                                .width(320.0)
                                .show_ui(ui, |ui| {
                                    for m in SingleGameLaunchMode::ALL {
                                        if ui.selectable_value(&mut model.settings.single_game_launch_mode, m, m.title()).changed() {
                                            changed = true;
                                        }
                                    }
                                });
                            ui.end_row();

                            ui.label(RichText::new("Free space buffer").color(theme::TEXT_SECONDARY));
                            if ui
                                .add(egui::Slider::new(&mut model.settings.save_buffer_percent, 5..=30).suffix("%"))
                                .changed()
                            {
                                changed = true;
                            }
                            ui.end_row();

                            ui.label(RichText::new("Quick menu hide delay").color(theme::TEXT_SECONDARY));
                            if ui
                                .add(
                                    egui::Slider::new(&mut model.settings.mymenu_overlay_delay_secs, 0.5..=5.0)
                                        .step_by(0.5)
                                        .suffix("s"),
                                )
                                .changed()
                            {
                                changed = true;
                            }
                            ui.end_row();
                        });

                    if ui
                        .add_enabled(
                            model.settings.target_core.supports_386_memory_managers(),
                            egui::Checkbox::new(&mut model.settings.include_qemm, "Include QEMM386 memory profile"),
                        )
                        .changed()
                    {
                        changed = true;
                    }
                    if ui
                        .checkbox(&mut model.settings.generate_readme_ans, "Generate MyMenu README.ANS info pages")
                        .changed()
                    {
                        changed = true;
                    }
                });

                // 2. AI ANSI Artist
                mac_card(ui, |ui| {
                    ui.label(RichText::new("AI ANSI Artist (Optional)").size(14.0).strong());
                    ui.add_space(4.0);
                    egui::Grid::new("settings_ai_grid")
                        .num_columns(2)
                        .spacing(Vec2::new(12.0, 8.0))
                        .show(ui, |ui| {
                            ui.label(RichText::new("Provider").color(theme::TEXT_SECONDARY));
                            egui::ComboBox::from_id_salt("set_ai_provider")
                                .selected_text(model.settings.ai_ansi_provider.title())
                                .width(340.0)
                                .show_ui(ui, |ui| {
                                    for p in AiAnsiProvider::ALL {
                                        if ui.selectable_value(&mut model.settings.ai_ansi_provider, p, p.title()).changed() {
                                            model.settings.ai_ansi_model = p.default_model().to_string();
                                            changed = true;
                                        }
                                    }
                                });
                            ui.end_row();

                            if model.settings.ai_ansi_provider == AiAnsiProvider::Gemini {
                                ui.label(RichText::new("Gemini API Key").color(theme::TEXT_SECONDARY));
                                ui.horizontal(|ui| {
                                    if ui
                                        .add(
                                            egui::TextEdit::singleline(&mut model.settings.ai_ansi_api_key)
                                                .password(true)
                                                .hint_text("Paste AIza… key from Google AI Studio")
                                                .desired_width(250.0),
                                        )
                                        .changed()
                                    {
                                        changed = true;
                                    }
                                    if ui.button("Get Key").clicked() {
                                        let _ = open::that("https://aistudio.google.com/apikey");
                                    }
                                });
                                ui.end_row();
                            } else if model.settings.ai_ansi_provider == AiAnsiProvider::LocalOpenAi {
                                ui.label(RichText::new("Server Endpoint").color(theme::TEXT_SECONDARY));
                                if ui
                                    .add(
                                        egui::TextEdit::singleline(&mut model.settings.ai_ansi_endpoint)
                                            .desired_width(340.0),
                                    )
                                    .changed()
                                {
                                    changed = true;
                                }
                                ui.end_row();
                            }

                            if model.settings.ai_ansi_provider != AiAnsiProvider::Off {
                                ui.label(RichText::new("Model").color(theme::TEXT_SECONDARY));
                                ui.vertical(|ui| {
                                    egui::ComboBox::from_id_salt("set_ai_model")
                                        .selected_text(&model.settings.ai_ansi_model)
                                        .width(340.0)
                                        .show_ui(ui, |ui| {
                                            for (id, lbl) in model.settings.ai_ansi_provider.preset_models() {
                                                if ui
                                                    .selectable_value(
                                                        &mut model.settings.ai_ansi_model,
                                                        (*id).to_string(),
                                                        *lbl,
                                                    )
                                                    .changed()
                                                {
                                                    changed = true;
                                                }
                                            }
                                        });
                                    if ui
                                        .add(
                                            egui::TextEdit::singleline(&mut model.settings.ai_ansi_model)
                                                .hint_text("Or enter custom model ID…")
                                                .desired_width(340.0),
                                        )
                                        .changed()
                                    {
                                        changed = true;
                                    }
                                });
                                ui.end_row();

                                ui.label(RichText::new("AI Art Layout").color(theme::TEXT_SECONDARY));
                                egui::ComboBox::from_id_salt("set_ai_layout")
                                    .selected_text(model.settings.ai_ansi_layout.title())
                                    .width(340.0)
                                    .show_ui(ui, |ui| {
                                        for l in AiAnsiLayout::ALL {
                                            if ui.selectable_value(&mut model.settings.ai_ansi_layout, l, l.title()).changed() {
                                                changed = true;
                                            }
                                        }
                                    });
                                ui.end_row();

                                ui.label(RichText::new("AI Title Style").color(theme::TEXT_SECONDARY));
                                egui::ComboBox::from_id_salt("set_ai_title")
                                    .selected_text(model.settings.ai_ansi_title_style.title())
                                    .width(340.0)
                                    .show_ui(ui, |ui| {
                                        for s in AiAnsiTitleStyle::ALL {
                                            if ui.selectable_value(&mut model.settings.ai_ansi_title_style, s, s.title()).changed() {
                                                changed = true;
                                            }
                                        }
                                    });
                                ui.end_row();
                            }
                        });
                });

                // 3. Locations & Developer
                mac_card(ui, |ui| {
                    ui.label(RichText::new("Locations & Engine").size(14.0).strong());
                    ui.add_space(4.0);
                    egui::Grid::new("settings_loc_grid")
                        .num_columns(2)
                        .spacing(Vec2::new(12.0, 8.0))
                        .show(ui, |ui| {
                            ui.label(RichText::new("eXoDOS folder").color(theme::TEXT_SECONDARY));
                            ui.horizontal(|ui| {
                                if ui.add(egui::TextEdit::singleline(&mut model.settings.collection).desired_width(320.0)).changed() {
                                    changed = true;
                                    refresh = true;
                                }
                                if ui.button("Choose…").clicked() {
                                    if let Some(d) = rfd::FileDialog::new().pick_folder() {
                                        model.settings.collection = HostTools::normalize_collection_root(&d.to_string_lossy());
                                        changed = true;
                                        refresh = true;
                                    }
                                }
                            });
                            ui.end_row();

                            ui.label(RichText::new("eXoWin3x folder").color(theme::TEXT_SECONDARY));
                            ui.horizontal(|ui| {
                                if ui.add(egui::TextEdit::singleline(&mut model.settings.win3x_collection).desired_width(320.0)).changed() {
                                    changed = true;
                                    refresh = true;
                                }
                                if ui.button("Choose…").clicked() {
                                    if let Some(d) = rfd::FileDialog::new().pick_folder() {
                                        model.settings.win3x_collection = HostTools::normalize_win3x_collection_root(&d.to_string_lossy());
                                        changed = true;
                                        refresh = true;
                                    }
                                }
                            });
                            ui.end_row();

                            ui.label(RichText::new("DOS boot media").color(theme::TEXT_SECONDARY));
                            ui.horizontal(|ui| {
                                if ui.add(egui::TextEdit::singleline(&mut model.settings.dosassets).desired_width(320.0)).changed() {
                                    changed = true;
                                    refresh = true;
                                }
                                if ui.button("Choose…").clicked() {
                                    pick_dos_boot_media(model);
                                }
                            });
                            ui.end_row();

                            ui.label(RichText::new("ExoDOSConverter").color(theme::TEXT_SECONDARY));
                            ui.horizontal(|ui| {
                                if ui.add(egui::TextEdit::singleline(&mut model.settings.converter).desired_width(320.0)).changed() {
                                    changed = true;
                                    refresh = true;
                                    reload_cat = true;
                                }
                                if ui.button("Choose…").clicked() {
                                    if let Some(d) = rfd::FileDialog::new().pick_folder() {
                                        model.settings.converter = d.to_string_lossy().to_string();
                                        changed = true;
                                        refresh = true;
                                        reload_cat = true;
                                    }
                                }
                            });
                            ui.end_row();
                        });

                    ui.add_space(6.0);
                    ui.horizontal(|ui| {
                        if ui.button("Reload Game Catalog").clicked() {
                            reload_cat = true;
                        }
                        if ui.button("Refresh Tool Checks").clicked() {
                            refresh = true;
                        }
                    });
                });
            });
        });

    if changed {
        model.save_settings();
    }
    if reload_cat {
        model.reload_catalog();
    }
    if refresh {
        model.refresh_environment();
    }
    if !open {
        model.show_settings = false;
    }
}

fn draw_full_preview_modal(ctx: &egui::Context, model: &mut PackModel) {
    if !model.show_preview_modal {
        return;
    }
    let mut open = true;
    let title = format!(
        "MyMenu ANSI Preview — {}",
        model.previewed_game_title.as_deref().unwrap_or("Preview")
    );
    egui::Window::new(title)
        .open(&mut open)
        .collapsible(false)
        .resizable(true)
        .anchor(egui::Align2::CENTER_CENTER, Vec2::ZERO)
        .default_size(Vec2::new(820.0, 580.0))
        .show(ctx, |ui| {
            ui.horizontal(|ui| {
                let sel_idx = match model.preview_tab {
                    PreviewTab::Readme => 0,
                    PreviewTab::Readme2 => 1,
                    PreviewTab::BoxArt => 2,
                };
                if let Some(n) = segmented_three(ui, ["README.ANS", "README2.ANS", "Box Art"], sel_idx) {
                    model.preview_tab = match n {
                        0 => PreviewTab::Readme,
                        1 => PreviewTab::Readme2,
                        _ => PreviewTab::BoxArt,
                    };
                    if model.preview_tab == PreviewTab::BoxArt {
                        model.ensure_box_art_loaded();
                    }
                }
            });
            ui.add_space(8.0);

            if model.preview_tab == PreviewTab::BoxArt {
                model.ensure_box_art_loaded();
                if let Some(tex) = &model.preview_box_tex {
                    let avail = ui.available_size();
                    let sz = tex.size_vec2();
                    let scale = (avail.x / sz.x.max(1.0)).min((avail.y - 16.0) / sz.y.max(1.0));
                    ui.vertical_centered(|ui| {
                        ui.image((tex.id(), sz * scale));
                    });
                } else {
                    ui.label("No Box Art available for this game.");
                }
            } else {
                let show_art = match model.preview_tab {
                    PreviewTab::Readme => model.settings.readme_preview_style == ReadmePreviewStyle::Art,
                    PreviewTab::Readme2 => model.settings.readme_preview_style != ReadmePreviewStyle::Art,
                    PreviewTab::BoxArt => false,
                };
                let tex = if show_art {
                    model.preview_art_tex.as_ref()
                } else {
                    model.preview_meta_tex.as_ref()
                };
                if let Some(t) = tex {
                    let avail_w = (ui.available_width() - 16.0).max(400.0);
                    let avail_h = (ui.available_height() - 16.0).max(250.0);
                    let scale = (avail_w / 640.0).min(avail_h / 400.0);
                    Frame::NONE
                        .fill(Color32::BLACK)
                        .corner_radius(CornerRadius::same(8))
                        .inner_margin(Margin::same(8))
                        .show(ui, |ui| {
                            ui.vertical_centered(|ui| {
                                ui.image((t.id(), Vec2::new(640.0 * scale, 400.0 * scale)));
                            });
                        });
                } else {
                    ui.spinner();
                }
            }
        });
    if !open {
        model.show_preview_modal = false;
    }
}
