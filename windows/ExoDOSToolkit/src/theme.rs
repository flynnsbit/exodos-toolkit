//! macOS Sonoma / Sequoia Dark Mode visual language for pure-Rust egui.

use eframe::egui::{
    self, Color32, CornerRadius, Frame, Margin, RichText, Stroke, Ui, Vec2, Visuals,
};

pub const BG_WINDOW: Color32 = Color32::from_rgb(0x1E, 0x1E, 0x20);
pub const BG_SIDEBAR: Color32 = Color32::from_rgb(0x23, 0x23, 0x26);
pub const BG_BAR: Color32 = Color32::from_rgb(0x27, 0x27, 0x2A);
pub const BG_CARD: Color32 = Color32::from_rgb(0x29, 0x29, 0x2C);
pub const BG_CONTROL: Color32 = Color32::from_rgb(0x32, 0x32, 0x36);
pub const BG_CONTROL_HOVER: Color32 = Color32::from_rgb(0x3C, 0x3C, 0x42);
pub const BG_LOG: Color32 = Color32::from_rgb(0x18, 0x18, 0x1A);

pub const BORDER_SUBTLE: Color32 = Color32::from_rgb(0x3C, 0x3C, 0x42);
pub const BORDER_DIVIDER: Color32 = Color32::from_rgb(0x34, 0x34, 0x3A);

pub const TEXT_PRIMARY: Color32 = Color32::from_rgb(0xF2, 0xF2, 0xF5);
pub const TEXT_SECONDARY: Color32 = Color32::from_rgb(0x9E, 0x9E, 0xA8);
pub const TEXT_TERTIARY: Color32 = Color32::from_rgb(0x70, 0x70, 0x7A);

pub const ACCENT: Color32 = Color32::from_rgb(0x0A, 0x84, 0xFF);
pub const ACCENT_FILL: Color32 = Color32::from_rgba_premultiplied(10, 132, 255, 44);
pub const ACCENT_BORDER: Color32 = Color32::from_rgba_premultiplied(10, 132, 255, 145);

pub const INDIGO: Color32 = Color32::from_rgb(0x5E, 0x5C, 0xE6);
pub const PURPLE: Color32 = Color32::from_rgb(0xBF, 0x5A, 0xF2);
pub const TEAL: Color32 = Color32::from_rgb(0x40, 0xC8, 0xE0);
pub const GREEN: Color32 = Color32::from_rgb(0x30, 0xD1, 0x58);
pub const ORANGE: Color32 = Color32::from_rgb(0xFF, 0x9F, 0x0A);
pub const RED: Color32 = Color32::from_rgb(0xFF, 0x45, 0x3A);

pub fn apply_macos_theme(ctx: &egui::Context) {
    let mut visuals = Visuals::dark();
    visuals.dark_mode = true;
    visuals.panel_fill = BG_WINDOW;
    visuals.window_fill = BG_CARD;
    visuals.extreme_bg_color = BG_LOG;
    visuals.faint_bg_color = BG_CONTROL;
    visuals.window_stroke = Stroke::new(1.0_f32, BORDER_SUBTLE);
    visuals.window_corner_radius = CornerRadius::same(10);
    visuals.menu_corner_radius = CornerRadius::same(8);
    visuals.selection.bg_fill = ACCENT_FILL;
    visuals.selection.stroke = Stroke::new(1.0_f32, ACCENT);
    visuals.hyperlink_color = ACCENT;
    visuals.override_text_color = Some(TEXT_PRIMARY);

    visuals.widgets.noninteractive.bg_fill = BG_CARD;
    visuals.widgets.noninteractive.weak_bg_fill = BG_CARD;
    visuals.widgets.noninteractive.bg_stroke = Stroke::new(1.0_f32, BORDER_DIVIDER);
    visuals.widgets.noninteractive.fg_stroke = Stroke::new(1.0_f32, TEXT_PRIMARY);
    visuals.widgets.noninteractive.corner_radius = CornerRadius::same(6);

    visuals.widgets.inactive.bg_fill = BG_CONTROL;
    visuals.widgets.inactive.weak_bg_fill = BG_CONTROL;
    visuals.widgets.inactive.bg_stroke = Stroke::new(1.0_f32, BORDER_SUBTLE);
    visuals.widgets.inactive.fg_stroke = Stroke::new(1.0_f32, TEXT_PRIMARY);
    visuals.widgets.inactive.corner_radius = CornerRadius::same(6);

    visuals.widgets.hovered.bg_fill = BG_CONTROL_HOVER;
    visuals.widgets.hovered.weak_bg_fill = BG_CONTROL_HOVER;
    visuals.widgets.hovered.bg_stroke = Stroke::new(1.0_f32, Color32::from_rgb(0x55, 0x55, 0x5E));
    visuals.widgets.hovered.fg_stroke = Stroke::new(1.0_f32, Color32::WHITE);
    visuals.widgets.hovered.corner_radius = CornerRadius::same(6);

    visuals.widgets.active.bg_fill = ACCENT;
    visuals.widgets.active.weak_bg_fill = ACCENT;
    visuals.widgets.active.bg_stroke = Stroke::new(1.0_f32, ACCENT);
    visuals.widgets.active.fg_stroke = Stroke::new(1.0_f32, Color32::WHITE);
    visuals.widgets.active.corner_radius = CornerRadius::same(6);

    ctx.set_visuals(visuals);

    let mut style = (*ctx.style()).clone();
    style.spacing.item_spacing = Vec2::new(8.0, 8.0);
    style.spacing.button_padding = Vec2::new(10.0, 5.0);
    style.spacing.interact_size.y = 24.0;
    style.spacing.combo_width = 260.0;
    style.spacing.scroll.bar_width = 7.0;
    ctx.set_style(style);
}

pub fn mac_card(ui: &mut Ui, add_contents: impl FnOnce(&mut Ui)) {
    Frame::NONE
        .fill(BG_CARD)
        .stroke(Stroke::new(1.0_f32, BORDER_SUBTLE))
        .corner_radius(CornerRadius::same(10))
        .inner_margin(Margin::same(14))
        .show(ui, |ui| {
            ui.set_width(ui.available_width());
            add_contents(ui);
        });
}

pub fn badge_pill(ui: &mut Ui, text: &str, color: Color32) {
    let fill = Color32::from_rgba_unmultiplied(color.r(), color.g(), color.b(), 36);
    Frame::NONE
        .fill(fill)
        .corner_radius(CornerRadius::same(12))
        .inner_margin(Margin::symmetric(9, 3))
        .show(ui, |ui| {
            ui.label(RichText::new(text).size(11.5).strong().color(color));
        });
}

pub fn filter_pill_button(ui: &mut Ui, label: &str, active: bool) -> egui::Response {
    let fill = if active { ACCENT_FILL } else { BG_CONTROL };
    let stroke = if active {
        Stroke::new(1.0_f32, ACCENT_BORDER)
    } else {
        Stroke::new(1.0_f32, BORDER_SUBTLE)
    };
    let text_color = if active { ACCENT } else { TEXT_PRIMARY };
    let btn = egui::Button::new(RichText::new(label).size(11.5).color(text_color))
        .fill(fill)
        .stroke(stroke)
        .corner_radius(CornerRadius::same(6))
        .min_size(Vec2::new(0.0, 24.0));
    ui.add(btn)
}

pub fn prominent_button(ui: &mut Ui, label: &str, enabled: bool) -> egui::Response {
    let fill = if enabled {
        ACCENT
    } else {
        Color32::from_rgb(0x2D, 0x45, 0x62)
    };
    let text_color = if enabled {
        Color32::WHITE
    } else {
        Color32::from_rgb(0x9A, 0xA8, 0xB8)
    };
    ui.add_enabled(
        enabled,
        egui::Button::new(RichText::new(label).size(13.0).strong().color(text_color))
            .fill(fill)
            .stroke(Stroke::NONE)
            .corner_radius(CornerRadius::same(7))
            .min_size(Vec2::new(0.0, 32.0)),
    )
}

pub fn inline_banner(
    ui: &mut Ui,
    tint: Color32,
    icon: &str,
    title: &str,
    message: &str,
    actions: impl FnOnce(&mut Ui),
) {
    let bg = Color32::from_rgba_unmultiplied(tint.r(), tint.g(), tint.b(), 26);
    let border = Color32::from_rgba_unmultiplied(tint.r(), tint.g(), tint.b(), 80);
    Frame::NONE
        .fill(bg)
        .stroke(Stroke::new(1.0_f32, border))
        .corner_radius(CornerRadius::same(8))
        .inner_margin(Margin::same(12))
        .show(ui, |ui| {
            ui.set_width(ui.available_width());
            ui.horizontal(|ui| {
                ui.label(RichText::new(icon).size(18.0).color(tint));
                ui.vertical(|ui| {
                    ui.label(RichText::new(title).size(13.0).strong().color(TEXT_PRIMARY));
                    ui.label(RichText::new(message).size(11.5).color(TEXT_SECONDARY));
                });
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), actions);
            });
        });
}

pub fn segmented_two(
    ui: &mut Ui,
    left_label: &str,
    right_label: &str,
    is_right: bool,
) -> Option<bool> {
    let mut clicked = None;
    Frame::NONE
        .fill(Color32::from_rgb(0x1B, 0x1B, 0x1E))
        .stroke(Stroke::new(1.0_f32, BORDER_SUBTLE))
        .corner_radius(CornerRadius::same(7))
        .inner_margin(Margin::same(2))
        .show(ui, |ui| {
            let half = ((ui.available_width() - 4.0) / 2.0).max(60.0);
            ui.horizontal(|ui| {
                ui.spacing_mut().item_spacing.x = 2.0;
                let left_fill = if !is_right { BG_CONTROL_HOVER } else { Color32::TRANSPARENT };
                let right_fill = if is_right { BG_CONTROL_HOVER } else { Color32::TRANSPARENT };
                let left_txt = if !is_right { TEXT_PRIMARY } else { TEXT_SECONDARY };
                let right_txt = if is_right { TEXT_PRIMARY } else { TEXT_SECONDARY };
                if ui
                    .add(
                        egui::Button::new(RichText::new(left_label).size(12.0).color(left_txt))
                            .fill(left_fill)
                            .stroke(Stroke::NONE)
                            .corner_radius(CornerRadius::same(5))
                            .min_size(Vec2::new(half, 22.0)),
                    )
                    .clicked()
                {
                    clicked = Some(false);
                }
                if ui
                    .add(
                        egui::Button::new(RichText::new(right_label).size(12.0).color(right_txt))
                            .fill(right_fill)
                            .stroke(Stroke::NONE)
                            .corner_radius(CornerRadius::same(5))
                            .min_size(Vec2::new(half, 22.0)),
                    )
                    .clicked()
                {
                    clicked = Some(true);
                }
            });
        });
    clicked
}

pub fn segmented_three(
    ui: &mut Ui,
    labels: [&str; 3],
    selected: usize,
) -> Option<usize> {
    let mut clicked = None;
    Frame::NONE
        .fill(Color32::from_rgb(0x1B, 0x1B, 0x1E))
        .stroke(Stroke::new(1.0_f32, BORDER_SUBTLE))
        .corner_radius(CornerRadius::same(7))
        .inner_margin(Margin::same(2))
        .show(ui, |ui| {
            ui.horizontal(|ui| {
                ui.spacing_mut().item_spacing.x = 2.0;
                for (idx, lbl) in labels.iter().enumerate() {
                    let active = idx == selected;
                    let fill = if active { BG_CONTROL_HOVER } else { Color32::TRANSPARENT };
                    let txt = if active { TEXT_PRIMARY } else { TEXT_SECONDARY };
                    if ui
                        .add(
                            egui::Button::new(RichText::new(*lbl).size(11.5).color(txt))
                                .fill(fill)
                                .stroke(Stroke::NONE)
                                .corner_radius(CornerRadius::same(5))
                                .min_size(Vec2::new(78.0, 21.0)),
                        )
                        .clicked()
                    {
                        clicked = Some(idx);
                    }
                }
            });
        });
    clicked
}
