// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// How words look, on a text block or on any control showing them: their font,
// their color and the room around them; and a label's lines, alignment,
// spacing and decorations.
// Design: docs/design/platforms/winui/controls.md#words

#include "Relay.h"

#include <algorithm>
#include <cmath>

#include <winrt/Windows.UI.h>
#include <winrt/Windows.UI.Text.h>
#include <winrt/Microsoft.UI.Text.h>
#include <winrt/Microsoft.UI.Xaml.Documents.h>
#include <winrt/Microsoft.UI.Xaml.Media.h>

using namespace stateui;
namespace media = winrt::Microsoft::UI::Xaml::Media;

namespace {
    /// A solid brush's color as 0xAARRGGBB; 0 for any other.
    double argb(media::Brush const &brush) {
        auto solid = brush.try_as<media::SolidColorBrush>();
        if (!solid) return 0;
        auto c = solid.Color();
        return static_cast<double>(static_cast<uint32_t>(c.A) << 24 | static_cast<uint32_t>(c.R) << 16
                                   | static_cast<uint32_t>(c.G) << 8 | c.B);
    }

    /// Runs `block` on a label's text block, or `control` on a control; the element is one or the other.
    template <typename OnBlock, typename OnControl>
    void either(StateUIObjectRef handle, OnBlock block, OnControl control) {
        auto object = as<IInspectable>(handle);
        if (auto text = wordsOf(object)) block(text);
        else if (auto other = object.try_as<controls::Control>()) control(other);
    }
}

extern "C" void stateui_winui_set_font(
    StateUIObjectRef handle, double size, int32_t weight, bool italic, bool tabularDigits, char const *family) {
    try {
        namespace documents = winrt::Microsoft::UI::Xaml::Documents;
        auto digits = [&](xaml::DependencyObject const &element) {
            if (tabularDigits) documents::Typography::SetNumeralAlignment(element, xaml::FontNumeralAlignment::Tabular);
            else element.ClearValue(documents::Typography::NumeralAlignmentProperty());
        };
        auto style = italic ? winrt::Windows::UI::Text::FontStyle::Italic : winrt::Windows::UI::Text::FontStyle::Normal;
        auto named = family && *family ? media::FontFamily(text(family)) : media::FontFamily{nullptr};
        auto apply = [&](auto const &element, auto sizeProperty, auto weightProperty, auto familyProperty) {
            if (size > 0) element.FontSize(size);
            else element.ClearValue(sizeProperty);
            if (weight > 0) element.FontWeight(winrt::Windows::UI::Text::FontWeight{static_cast<uint16_t>(weight)});
            else element.ClearValue(weightProperty);
            element.FontStyle(style);
            if (named) element.FontFamily(named);
            else element.ClearValue(familyProperty);
            digits(element);
        };
        either(handle,
            [&](controls::TextBlock const &block) {
                apply(block, controls::TextBlock::FontSizeProperty(), controls::TextBlock::FontWeightProperty(),
                      controls::TextBlock::FontFamilyProperty());
            },
            [&](controls::Control const &control) {
                apply(control, controls::Control::FontSizeProperty(), controls::Control::FontWeightProperty(),
                      controls::Control::FontFamilyProperty());
                // A button's words are a caption of the host's, which sets its own digits.
                if (auto caption = captionOf(control)) digits(caption);
            });
    } catch (...) {
        report("setting a font");
    }
}

extern "C" void stateui_winui_set_character_spacing(StateUIObjectRef handle, int32_t thousandths) {
    try {
        either(handle,
            [&](controls::TextBlock const &block) { block.CharacterSpacing(thousandths); },
            [&](controls::Control const &control) {
                control.CharacterSpacing(thousandths);
                // A button's words are a caption of the host's, which spaces its own letters.
                if (auto caption = captionOf(control)) caption.CharacterSpacing(thousandths);
            });
    } catch (...) {
        report("spacing letters");
    }
}

extern "C" void stateui_winui_set_text_scales(StateUIObjectRef handle, bool scales) {
    try {
        either(handle,
            [&](controls::TextBlock const &block) { block.IsTextScaleFactorEnabled(scales); },
            [&](controls::Control const &control) {
                control.IsTextScaleFactorEnabled(scales);
                // A button's words are a caption of the host's, which scales its own.
                if (auto caption = captionOf(control)) caption.IsTextScaleFactorEnabled(scales);
            });
    } catch (...) {
        report("scaling words");
    }
}

extern "C" bool stateui_winui_text_scales(StateUIObjectRef handle) {
    try {
        bool scales = true;
        either(handle,
            [&](controls::TextBlock const &block) { scales = block.IsTextScaleFactorEnabled(); },
            [&](controls::Control const &control) {
                auto caption = captionOf(control);
                scales = caption ? caption.IsTextScaleFactorEnabled() : control.IsTextScaleFactorEnabled();
            });
        return scales;
    } catch (...) {
        report("reading whether words scale");
        return true;
    }
}

extern "C" void stateui_winui_set_foreground(StateUIObjectRef handle, bool has, uint32_t argb) {
    try {
        auto brush = has ? media::SolidColorBrush(color(argb)) : media::SolidColorBrush{nullptr};
        either(handle,
            [&](controls::TextBlock const &block) {
                if (has) block.Foreground(brush);
                else block.ClearValue(controls::TextBlock::ForegroundProperty());
            },
            [&](controls::Control const &control) {
                // A button takes its words' color from the keys its style and its template read, at rest, under the
                // pointer and pressed - an accent button's of its own - and never as its own: its template's
                // disabled state stands, the color written again while it cannot be chosen.
                // Design: docs/design/platforms/winui/controls.md#a-buttons-words
                auto link = control.try_as<controls::HyperlinkButton>();
                if (link || control.try_as<controls::Button>()) {
                    control.ClearValue(controls::Control::ForegroundProperty());
                    std::vector<std::pair<std::wstring, xaml::Media::Brush>> brushes;
                    auto kinds = link ? std::vector<std::wstring>{L"HyperlinkButton"}
                                      : std::vector<std::wstring>{L"Button", L"AccentButton"};
                    for (auto const &kind : kinds)
                        for (std::wstring state : {L"", L"PointerOver", L"Pressed"})
                            brushes.emplace_back(kind + L"Foreground" + state, brush);
                    return writeResources(control, brushes);
                }
                if (has) control.Foreground(brush);
                else control.ClearValue(controls::Control::ForegroundProperty());
                // A split button's template reads keys of its own under the pointer and pressed.
                if (!control.try_as<controls::SplitButton>()) return;
                std::vector<std::pair<std::wstring, xaml::Media::Brush>> brushes;
                for (std::wstring state : {L"", L"PointerOver", L"Pressed"})
                    brushes.emplace_back(L"SplitButtonForeground" + state, brush);
                writeResources(control, brushes);
            });
    } catch (...) {
        report("coloring words");
    }
}

extern "C" void stateui_winui_set_padding(
    StateUIObjectRef handle, bool has, double left, double top, double right, double bottom
) {
    try {
        xaml::Thickness room{left, top, right, bottom};
        either(handle,
            [&](controls::TextBlock const &block) {
                if (has) block.Padding(room);
                else block.ClearValue(controls::TextBlock::PaddingProperty());
            },
            [&](controls::Control const &control) {
                if (has) control.Padding(room);
                else control.ClearValue(controls::Control::PaddingProperty());
            });
    } catch (...) {
        report("setting the room around words");
    }
}

extern "C" void stateui_winui_frame_words(
    StateUIObjectRef handle, bool framed, bool atItsPlace, double left, double top, double right, double bottom,
    double paddingLeft, double paddingTop, double paddingRight, double paddingBottom, double width, double height,
    double *applied
) {
    try {
        applied[0] = applied[1] = applied[2] = applied[3] = 0;
        auto object = as<IInspectable>(handle);
        // A text's block in its border, a button's content in its box: the room each stands in is the element's
        // inside its edge.
        xaml::FrameworkElement words{nullptr};
        xaml::Thickness edge{};
        if (auto block = wordsOf(object)) {
            words = block;
            if (auto border = object.try_as<controls::Border>()) edge = border.BorderThickness();
        } else if (auto button = object.try_as<controls::ContentControl>()) {
            words = button.Content().try_as<xaml::FrameworkElement>();
            edge = button.BorderThickness();
        }
        if (!words) return;
        // A bound text's border stands at exactly its place while its frame stands: WinUI measures it there whatever
        // constraint it reuses, so its words take the frame's size.
        auto border = object.try_as<controls::Border>();
        if (border && !(framed && atItsPlace)) {
            border.ClearValue(xaml::FrameworkElement::WidthProperty());
            border.ClearValue(xaml::FrameworkElement::HeightProperty());
        }
        if (!framed) {
            words.ClearValue(xaml::FrameworkElement::MarginProperty());
            words.ClearValue(xaml::UIElement::ClipProperty());
            return;
        }
        // WinUI rounds a margin to its pixels as it lays out: one on them stands where it is written.
        auto scale = words.XamlRoot() ? words.XamlRoot().RasterizationScale() : 1.0;
        auto pixel = [&](double distance) { return std::round(distance * scale) / scale; };
        xaml::Thickness margin{
            pixel(paddingLeft + left), pixel(paddingTop + top), pixel(paddingRight + right),
            pixel(paddingBottom + bottom)};
        applied[0] = margin.Left - pixel(paddingLeft);
        applied[1] = margin.Top - pixel(paddingTop);
        applied[2] = margin.Right - pixel(paddingRight);
        applied[3] = margin.Bottom - pixel(paddingBottom);
        words.Margin(margin);
        media::RectangleGeometry room;
        room.Rect({static_cast<float>(-margin.Left), static_cast<float>(-margin.Top),
                   static_cast<float>(std::max(0.0, width - edge.Left - edge.Right)),
                   static_cast<float>(std::max(0.0, height - edge.Top - edge.Bottom))});
        words.Clip(room);
        if (border && atItsPlace) {
            border.Width(width);
            border.Height(height);
        }
    } catch (...) {
        report("standing words in their frame");
    }
}

extern "C" void stateui_winui_fold_padding(
    StateUIObjectRef handle, bool fold, bool has, double left, double top, double right, double bottom, double *room
) {
    try {
        auto control = as<controls::Control>(handle);
        if (has) control.Padding(xaml::Thickness{left, top, right, bottom});
        else control.ClearValue(controls::Control::PaddingProperty());
        if (!fold) return;
        auto padding = control.Padding();
        room[0] = padding.Left;
        room[1] = padding.Top;
        room[2] = padding.Right;
        room[3] = padding.Bottom;
        control.Padding(xaml::Thickness{0, 0, 0, 0});
    } catch (...) {
        report("folding a control's padding");
    }
}

extern "C" void stateui_winui_text_set_lines(StateUIObjectRef handle, bool wraps, int32_t lines, bool trims) {
    try {
        auto block = labelWords(handle);
        block.TextWrapping(wraps ? xaml::TextWrapping::Wrap : xaml::TextWrapping::NoWrap);
        block.TextTrimming(trims ? xaml::TextTrimming::CharacterEllipsis : xaml::TextTrimming::None);
        block.MaxLines(std::max(0, lines));
    } catch (...) {
        report("setting a label's lines");
    }
}

extern "C" void stateui_winui_text_set_alignment(StateUIObjectRef handle, int32_t horizontal) {
    try {
        auto aligned = xaml::TextAlignment::Start;
        switch (static_cast<StateUITextAlignment>(horizontal)) {
        case StateUITextAlignmentStart: aligned = xaml::TextAlignment::Start; break;
        case StateUITextAlignmentCenter: aligned = xaml::TextAlignment::Center; break;
        case StateUITextAlignmentEnd: aligned = xaml::TextAlignment::End; break;
        }
        labelWords(handle).TextAlignment(aligned);
    } catch (...) {
        report("aligning a label's words");
    }
}

extern "C" void stateui_winui_text_set_spacing(StateUIObjectRef handle, int32_t letterSpacing, double lineHeight) {
    try {
        auto block = labelWords(handle);
        block.CharacterSpacing(letterSpacing);
        block.LineStackingStrategy(lineHeight > 0 ? xaml::LineStackingStrategy::BlockLineHeight
                                                  : xaml::LineStackingStrategy::MaxHeight);
        block.LineHeight(lineHeight > 0 ? lineHeight : 0);
    } catch (...) {
        report("spacing a label's words");
    }
}

extern "C" void stateui_winui_text_set_runs(StateUIObjectRef handle, StateUIWordsRun const *runs, int32_t count) {
    try {
        namespace documents = winrt::Microsoft::UI::Xaml::Documents;
        using winrt::Windows::UI::Text::TextDecorations;
        auto block = labelWords(handle);
        auto inlines = block.Inlines();
        auto highlighters = block.TextHighlighters();
        inlines.Clear();
        highlighters.Clear();
        int32_t at = 0;
        for (int32_t index = 0; index < count; ++index) {
            auto const &run = runs[index];
            documents::Run piece;
            auto words = text(run.text);
            piece.Text(words);
            if (run.hasColor) piece.Foreground(media::SolidColorBrush(color(run.color)));
            if (run.size > 0) piece.FontSize(run.size);
            if (run.weight > 0) piece.FontWeight(winrt::Windows::UI::Text::FontWeight{static_cast<uint16_t>(run.weight)});
            if (run.italic) piece.FontStyle(winrt::Windows::UI::Text::FontStyle::Italic);
            if (run.tabularDigits) documents::Typography::SetNumeralAlignment(piece, xaml::FontNumeralAlignment::Tabular);
            auto lines = TextDecorations::None;
            if (run.underline) lines = lines | TextDecorations::Underline;
            if (run.strikethrough) lines = lines | TextDecorations::Strikethrough;
            if (lines != TextDecorations::None) piece.TextDecorations(lines);
            if (run.family && *run.family) piece.FontFamily(media::FontFamily(text(run.family)));
            piece.CharacterSpacing(run.spacing);
            inlines.Append(piece);

            // A run's background is a highlighter over its part of the words; its own color stays on them.
            auto length = static_cast<int32_t>(words.size());
            if (run.hasBackground && length > 0) {
                documents::TextHighlighter highlighter;
                highlighter.Background(media::SolidColorBrush(color(run.background)));
                highlighter.Foreground(run.hasColor ? media::SolidColorBrush(color(run.color)) : block.Foreground());
                highlighter.Ranges().Append(documents::TextRange{at, length});
                highlighters.Append(highlighter);
            }
            at += length;
        }
    } catch (...) {
        report("setting a label's runs of words");
    }
}

extern "C" int32_t stateui_winui_text_runs(StateUIObjectRef handle, double *values, int32_t capacity) {
    try {
        namespace documents = winrt::Microsoft::UI::Xaml::Documents;
        using winrt::Windows::UI::Text::TextDecorations;
        auto block = labelWords(handle);
        int32_t count = 0, at = 0;
        for (auto const &piece : block.Inlines()) {
            auto run = piece.try_as<documents::Run>();
            if (!run) continue;
            auto length = static_cast<int32_t>(run.Text().size());
            double background = 0;
            for (auto const &highlighter : block.TextHighlighters())
                for (auto const &range : highlighter.Ranges())
                    if (range.StartIndex == at && range.Length == length) background = argb(highlighter.Background());
            if (6 * (count + 1) <= capacity) {
                auto *slot = values + 6 * count;
                slot[0] = run.ReadLocalValue(documents::TextElement::ForegroundProperty()) == xaml::DependencyProperty::UnsetValue()
                    ? 0 : argb(run.Foreground());
                slot[1] = run.ReadLocalValue(documents::TextElement::FontSizeProperty()) == xaml::DependencyProperty::UnsetValue()
                    ? 0 : run.FontSize();
                slot[2] = run.FontWeight().Weight;
                slot[3] = (run.FontStyle() == winrt::Windows::UI::Text::FontStyle::Italic ? 1 : 0)
                    + (documents::Typography::GetNumeralAlignment(run) == xaml::FontNumeralAlignment::Tabular ? 2 : 0);
                auto lines = run.TextDecorations();
                slot[4] = ((lines & TextDecorations::Underline) == TextDecorations::Underline ? 1 : 0)
                    + ((lines & TextDecorations::Strikethrough) == TextDecorations::Strikethrough ? 2 : 0);
                slot[5] = background;
            }
            ++count;
            at += length;
        }
        return count;
    } catch (...) {
        report("reading a label's runs");
        return 0;
    }
}

extern "C" void stateui_winui_text_set_decorations(StateUIObjectRef handle, bool underline, bool strikethrough) {
    try {
        using winrt::Windows::UI::Text::TextDecorations;
        auto lines = TextDecorations::None;
        if (underline) lines = lines | TextDecorations::Underline;
        if (strikethrough) lines = lines | TextDecorations::Strikethrough;
        labelWords(handle).TextDecorations(lines);
    } catch (...) {
        report("decorating a label's words");
    }
}

extern "C" void stateui_winui_text_style(StateUIObjectRef handle, double *style) {
    try {
        either(handle,
            [&](controls::TextBlock const &block) {
                style[0] = block.FontSize();
                style[1] = block.FontWeight().Weight;
                style[2] = block.MaxLines();
                style[3] = static_cast<double>(block.TextAlignment());
                style[4] = argb(block.Foreground());
            },
            [&](controls::Control const &control) {
                style[0] = control.FontSize();
                style[1] = control.FontWeight().Weight;
                style[2] = 0;
                style[3] = 0;
                style[4] = argb(control.Foreground());
            });
    } catch (...) {
        report("reading how words look");
    }
}
