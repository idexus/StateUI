// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a test reads of what WinUI holds, by the property's name: the relay's
// one reader, so a test of the contract reads the native control rather than
// what the host last wrote. And what the dialogs ask, the screen reader was
// told and Windows was handed to launch, which WinUI keeps nowhere a test can
// ask.
// Design: docs/design/platforms/winui/relay.md#what-a-test-reads

#include "Figure.h"

#include <cstdio>
#include <cstring>
#include <optional>
#include <string>
#include <vector>

#include <winrt/Windows.Globalization.DateTimeFormatting.h>
#include <winrt/Windows.UI.h>
#include <winrt/Windows.UI.Text.h>
#include <winrt/Microsoft.UI.Composition.h>
#include <winrt/Microsoft.UI.Xaml.Automation.h>
#include <winrt/Microsoft.UI.Xaml.Documents.h>
#include <winrt/Microsoft.UI.Xaml.Hosting.h>
#include <winrt/Microsoft.UI.Xaml.Media.Imaging.h>
#include <winrt/Microsoft.UI.Xaml.Shapes.h>

using namespace stateui;
namespace media = winrt::Microsoft::UI::Xaml::Media;
namespace shapes = winrt::Microsoft::UI::Xaml::Shapes;

namespace {
    std::string number(double value) {
        char words[32];
        std::snprintf(words, sizeof words, "%.10g", value);
        return words;
    }

    /// How the items of a bar's two command bars stand in the room the bar's holder gives `head`: the room, then each
    /// item - "L" or "T" for its edge, its right edge in that room, "o" where it stands behind its bar's own "more".
    std::string fitIn(ActionEdges const &edges, controls::Grid const &head) {
        auto holder = xaml::Media::VisualTreeHelper::GetParent(head).try_as<xaml::FrameworkElement>();
        auto room = holder ? holder : head.as<xaml::FrameworkElement>();
        std::string said = "room " + number(room.ActualWidth());
        for (auto const &[side, bar] : {std::pair{"L", edges.leading}, std::pair{"T", edges.trailing}}) {
            for (auto const &command : bar.PrimaryCommands()) {
                auto element = command.as<xaml::FrameworkElement>();
                bool behind = command.as<controls::ICommandBarElement>().IsInOverflow();
                auto right = behind || element.ActualWidth() <= 0
                    ? -1.0f
                    : element.TransformToVisual(room).TransformPoint({static_cast<float>(element.ActualWidth()), 0}).X;
                said += std::string(" ") + side + ":" + number(right) + (behind ? "o" : "");
            }
        }
        return said;
    }

    std::string flag(bool value) {
        return value ? "1" : "0";
    }

    std::string narrow(winrt::hstring const &words) {
        return winrt::to_string(words);
    }

    /// A solid brush's color as #AARRGGBB, its own opacity taken into it; empty for none or another brush.
    std::string color(media::Brush const &brush) {
        auto solid = brush ? brush.try_as<media::SolidColorBrush>() : media::SolidColorBrush{nullptr};
        if (!solid) return "";
        auto made = solid.Color();
        auto alpha = static_cast<unsigned>(made.A * solid.Opacity() + 0.5);
        char words[10];
        std::snprintf(words, sizeof words, "#%02X%02X%02X%02X", alpha, made.R, made.G, made.B);
        return words;
    }

    /// A ground as a test reads it: a color, "acrylic" with its color and luminosity, "linear" with its two points
    /// and each stop's color at its offset, or nothing for WinUI's own.
    std::string groundText(media::Brush const &own) {
        if (auto linear = own ? own.try_as<media::LinearGradientBrush>() : nullptr) {
            auto from = linear.StartPoint();
            auto to = linear.EndPoint();
            auto words = "linear " + number(from.X) + " " + number(from.Y) + " " + number(to.X) + " " + number(to.Y);
            for (auto const &stop : linear.GradientStops())
                words += " " + color(media::SolidColorBrush(stop.Color())) + "@" + number(stop.Offset());
            return words;
        }
        if (auto acrylic = own ? own.try_as<media::AcrylicBrush>() : nullptr) {
            auto luminosity = acrylic.TintLuminosityOpacity();
            return "acrylic " + color(media::SolidColorBrush(acrylic.TintColor())) + " " +
                   number(luminosity ? luminosity.Value() : 0);
        }
        return own ? color(own) : std::string();
    }

    std::string sides(xaml::Thickness const &thickness) {
        return number(thickness.Left) + "," + number(thickness.Top) + "," + number(thickness.Right) + "," +
               number(thickness.Bottom);
    }

    std::string corners(xaml::CornerRadius const &radius) {
        return number(radius.TopLeft) + "," + number(radius.TopRight) + "," + number(radius.BottomRight) + "," +
               number(radius.BottomLeft);
    }

    /// The day `time` falls on, read as the picker's days are written (`dayOf`).
    std::string day(winrt::Windows::Foundation::DateTime const &time) {
        int32_t parts[3];
        dayOf(time, parts);
        char words[16];
        std::snprintf(words, sizeof words, "%04d-%02d-%02d", parts[0], parts[1], parts[2]);
        return words;
    }

    /// The block a toggle's template draws its words in - a switch's header, a box's or a button's content - found
    /// by its words; null for another element, or one not laid out yet.
    controls::TextBlock toggleWords(IInspectable const &object) {
        winrt::hstring words;
        if (auto toggle = object.try_as<controls::ToggleSwitch>()) {
            words = winrt::unbox_value_or<winrt::hstring>(toggle.Header(), L"");
        } else if (auto button = object.try_as<controls::Primitives::ToggleButton>()) {
            words = winrt::unbox_value_or<winrt::hstring>(button.Content(), L"");
        }
        if (words.empty()) return nullptr;
        std::vector<xaml::DependencyObject> pending{object.as<xaml::DependencyObject>()};
        while (!pending.empty()) {
            auto each = pending.back();
            pending.pop_back();
            if (auto block = each.try_as<controls::TextBlock>(); block && block.Text() == words) return block;
            for (int32_t at = media::VisualTreeHelper::GetChildrenCount(each) - 1; at >= 0; --at)
                pending.push_back(media::VisualTreeHelper::GetChild(each, at));
        }
        return nullptr;
    }

    /// How words are written on a text block or a control - a toggle's font where its template draws its words,
    /// nothing before it does.
    std::optional<std::string> font(IInspectable const &object, std::string_view what) {
        auto text = wordsOf(object);
        bool toggle = object.try_as<controls::ToggleSwitch>() || object.try_as<controls::Primitives::ToggleButton>();
        bool fontRead = what == "fontSize" || what == "fontWeight" || what == "italic" || what == "tabularDigits"
            || what == "fontFamily" || what == "textScales";
        if (!text && toggle && fontRead) {
            text = toggleWords(object);
            if (!text) return std::nullopt;
        }
        auto control = object.try_as<controls::Control>();
        if (!text && !control) return std::nullopt;
        if (what == "fontSize") return number(text ? text.FontSize() : control.FontSize());
        if (what == "fontWeight") return number(text ? text.FontWeight().Weight : control.FontWeight().Weight);
        if (what == "italic") {
            return flag((text ? text.FontStyle() : control.FontStyle()) == winrt::Windows::UI::Text::FontStyle::Italic);
        }
        if (what == "tabularDigits") {
            auto alignment = text ? winrt::Microsoft::UI::Xaml::Documents::Typography::GetNumeralAlignment(text)
                                  : winrt::Microsoft::UI::Xaml::Documents::Typography::GetNumeralAlignment(control);
            return flag(alignment == xaml::FontNumeralAlignment::Tabular);
        }
        if (what == "fontFamily") return narrow((text ? text.FontFamily() : control.FontFamily()).Source());
        if (what == "letterSpacing") return number(text ? text.CharacterSpacing() : control.CharacterSpacing());
        if (what == "textScales") {
            return flag(text ? text.IsTextScaleFactorEnabled() : control.IsTextScaleFactorEnabled());
        }
        // A toggle's words take the color its style reads from the resources the host writes.
        if (what == "foreground" && object.try_as<controls::ToggleSwitch>())
            return color(ownBrush(control.Resources(), L"ToggleSwitchHeaderForeground"));
        if (what == "foreground" && object.try_as<controls::CheckBox>())
            return color(ownBrush(control.Resources(), L"CheckBoxForegroundUnchecked"));
        if (what == "foreground" && winrt::get_class_name(object) == L"Microsoft.UI.Xaml.Controls.Primitives.ToggleButton")
            return color(ownBrush(control.Resources(), L"ToggleButtonForeground"));
        if (what == "foreground") return color(text ? text.Foreground() : control.Foreground());
        if (what == "padding") return sides(text ? text.Padding() : control.Padding());
        return std::nullopt;
    }

    /// The box a button's picture stands in, alone or beside its words in its content; null where it shows none.
    controls::Viewbox pictureBox(IInspectable const &content) {
        auto box = content.try_as<controls::Viewbox>();
        if (auto both = content.try_as<controls::StackPanel>())
            for (auto const &child : both.Children())
                if (auto found = child.try_as<controls::Viewbox>()) box = found;
        return box;
    }

    /// A button's picture, a Button's and a toggle's button's alike: the file it shows, where it stands beside the
    /// words (StateUI's IconSide), how far from them, its square as WinUI lays it out - its side, the larger - and how
    /// it fills the room alone (WinUI's Stretch).
    std::optional<std::string> picture(controls::ContentControl const &shown, std::string_view what) {
        auto content = shown.Content();
        auto both = content.try_as<controls::StackPanel>();
        auto box = pictureBox(content);
        if (what == "icon") return box && box.Child() ? winrt::to_string(shownName(box.Child())) : "";
        if (what == "stretch") return box ? number(static_cast<int32_t>(box.Stretch())) : "";
        if (what == "iconSpacing") return both ? number(both.Spacing()) : "";
        if (what == "iconSize") return box ? number(std::max(box.ActualWidth(), box.ActualHeight())) : "";
        if (what == "iconSide") {
            if (!both) return std::string("0");
            auto first = both.Children().GetAt(0).try_as<controls::Viewbox>() != nullptr;
            auto across = both.Orientation() == controls::Orientation::Horizontal;
            return number(across ? (first ? 0 : 2) : (first ? 1 : 3));
        }
        return std::nullopt;
    }

    /// The picture a toggle's button shows - as a button stands one; none for any other control, a check box among
    /// them, which is a toggle button too.
    std::optional<std::string> toggleButton(IInspectable const &object, std::string_view what) {
        if (winrt::get_class_name(object) != L"Microsoft.UI.Xaml.Controls.Primitives.ToggleButton") return std::nullopt;
        return picture(object.as<controls::ContentControl>(), what);
    }

    /// What a button shows: how its words break, its picture - the file, where it stands beside the words
    /// (StateUI's IconSide), how far from them, and how it fills the room alone (WinUI's Stretch) - whether it is
    /// a DropDownButton, showing the arrow its menu opens by, and whether its click opens a flyout.
    std::optional<std::string> button(IInspectable const &object, std::string_view what) {
        // A Button, or a link's HyperlinkButton, which shows its words and picture as one.
        auto plain = object.try_as<controls::Button>();
        if (!plain && !object.try_as<controls::HyperlinkButton>()) return std::nullopt;
        auto shown = object.as<controls::ContentControl>();
        if (what == "showsMenuArrow") return flag(object.try_as<controls::DropDownButton>() != nullptr);
        if (what == "opensFlyout") return flag(plain && plain.Flyout() != nullptr);
        if (what == "captionWidth") {
            auto caption = captionOf(object);
            if (!caption) return std::string();
            return number(caption.ActualWidth());
        }
        if (what == "captionBottom") {
            auto caption = captionOf(object);
            if (!caption) return std::string();
            auto bottom = caption.TransformToVisual(shown).TransformPoint({0, static_cast<float>(caption.ActualHeight())});
            return number(bottom.Y);
        }
        // The color its words draw in, as its template's state leaves them.
        if (what == "wordsColor") {
            auto caption = captionOf(object);
            return caption ? color(caption.Foreground()) : std::string();
        }
        if (what == "wrapping" || what == "trimming") {
            auto caption = captionOf(object);
            if (!caption) return std::string();
            return number(what == "wrapping" ? static_cast<int32_t>(caption.TextWrapping())
                                             : static_cast<int32_t>(caption.TextTrimming()));
        }
        return picture(shown, what);
    }

    /// What a text block alone holds; its runs' words, each ended by the unit separator but the last.
    std::optional<std::string> block(controls::TextBlock const &text, std::string_view what) {
        if (what == "selectable") return flag(text.IsTextSelectionEnabled());
        if (what == "runs") {
            std::string words;
            bool first = true;
            for (auto const &inline_ : text.Inlines()) {
                auto run = inline_.try_as<winrt::Microsoft::UI::Xaml::Documents::Run>();
                if (!run) continue;
                words += (first ? "" : "\x1f") + narrow(run.Text());
                first = false;
            }
            return words;
        }
        if (what == "runFamilies" || what == "runSpacings") {
            // Each run's own family, empty for the label's; each run's space between its letters.
            namespace documents = winrt::Microsoft::UI::Xaml::Documents;
            std::string values;
            bool first = true;
            for (auto const &inline_ : text.Inlines()) {
                auto run = inline_.try_as<documents::Run>();
                if (!run) continue;
                values += first ? "" : "\x1f";
                if (what == "runSpacings") values += std::to_string(run.CharacterSpacing());
                else if (run.ReadLocalValue(documents::TextElement::FontFamilyProperty())
                         != xaml::DependencyProperty::UnsetValue()) {
                    values += narrow(run.FontFamily().Source());
                }
                first = false;
            }
            return values;
        }
        if (what == "lineHeight") return number(text.LineHeight());
        if (what == "decorations") return number(static_cast<int32_t>(text.TextDecorations()));
        if (what == "textAlignment") return number(static_cast<int32_t>(text.TextAlignment()));
        if (what == "wrapping") return number(static_cast<int32_t>(text.TextWrapping()));
        if (what == "trimming") return number(static_cast<int32_t>(text.TextTrimming()));
        if (what == "trimmed") return flag(text.IsTextTrimmed());
        if (what == "maxLines") return number(text.MaxLines());
        if (what == "verticalAlignment") return number(static_cast<int32_t>(text.VerticalAlignment()));
        return std::nullopt;
    }

    /// What a field holds: a text box, a password box, or the text box a search box's template holds.
    std::optional<std::string> field(IInspectable const &object, std::string_view what) {
        auto box = object.try_as<controls::TextBox>();
        if (auto search = object.try_as<controls::AutoSuggestBox>()) {
            if (what == "search") return "1";
            if (what == "password") return "0";
            if (what == "placeholder") return narrow(search.PlaceholderText());
            // Its placeholder's color stands in its resources, under the name its text box's template reads.
            if (what == "placeholderForeground") {
                auto key = winrt::box_value(L"TextControlPlaceholderForeground");
                auto resources = search.Resources();
                return resources.HasKey(key) ? color(resources.Lookup(key).as<media::Brush>()) : "";
            }
            box = first<controls::TextBox>(search);
        }
        if (what == "search") return "0";
        if (auto password = object.try_as<controls::PasswordBox>()) {
            if (what == "password") return "1";
            if (what == "placeholder") return narrow(password.PlaceholderText());
            if (what == "maxLength") return number(password.MaxLength());
            return std::nullopt;
        }
        if (!box) return std::nullopt;
        if (what == "password") return "0";
        if (what == "placeholder") return narrow(box.PlaceholderText());
        if (what == "placeholderForeground") return color(box.PlaceholderForeground());
        if (what == "maxLength") return number(box.MaxLength());
        if (what == "textAlignment") return number(static_cast<int32_t>(box.TextAlignment()));
        return std::nullopt;
    }

    /// What a shape - a WinUI Path, or the box a layout paints behind its children - is painted with.
    std::optional<std::string> painted(shapes::Shape const &shape, std::string_view what) {
        if (what == "fill") return groundText(shape.Fill());
        if (what == "stroke") return color(shape.Stroke());
        if (what == "strokeThickness") return number(shape.StrokeThickness());
        if (what == "dashes") {
            std::string words;
            for (auto dash : shape.StrokeDashArray()) words += (words.empty() ? "" : ";") + number(dash);
            return words;
        }
        if (what == "dashOffset") return number(shape.StrokeDashOffset());
        if (what == "cap") return number(static_cast<int32_t>(shape.StrokeStartLineCap()));
        if (what == "join") return number(static_cast<int32_t>(shape.StrokeLineJoin()));
        if (what == "miter") return number(shape.StrokeMiterLimit());
        if (what == "stretch") return number(static_cast<int32_t>(shape.Stretch()));
        if (what == "radius") {
            auto rectangle = shape.try_as<shapes::Rectangle>();
            return number(rectangle ? rectangle.RadiusX() : 0);
        }
        if (what == "ellipse") return flag(static_cast<bool>(shape.try_as<shapes::Ellipse>()));
        return std::nullopt;
    }

    /// Each action a bar's commands hold, in order - those on a capsule in turn - each told whether a group's room
    /// stands before it: its button behind "more", its container standing alone, or its control on a capsule.
    template <typename Commands, typename Each>
    void eachAction(Commands const &commands, Each each) {
        bool parted = false;
        for (auto const &command : commands) {
            if (command.template try_as<controls::AppBarSeparator>()) {
                parted = true;
                continue;
            }
            auto contained = command.template try_as<controls::AppBarElementContainer>();
            if (contained && capsuleRow(contained)) {
                for (auto const &control : composedActions(contained)) {
                    each(IInspectable(control), parted);
                    parted = false;
                }
                continue;
            }
            each(IInspectable(command), parted);
            parted = false;
        }
    }

    /// The page's action at `place` in the list the chrome was given, at either edge or behind "more".
    IInspectable action(controls::TitleBar const &bar, int32_t place) {
        IInspectable found{nullptr};
        for (auto const &commands :
             {leadingActions(bar).PrimaryCommands(), trailingActions(bar).PrimaryCommands(),
              trailingActions(bar).SecondaryCommands()})
            eachAction(commands, [&](IInspectable const &element, bool) {
                auto framework = element.try_as<xaml::FrameworkElement>();
                if (!found && framework && winrt::unbox_value_or<int32_t>(framework.Tag(), -1) == place) found = element;
            });
        return found;
    }

    /// The capsule the action at `place` stands on among a bar's `edges`, as the bar's commands hold it: of how many
    /// ("on <count>"), or none, alone in its container ("bare"); nothing for one behind "more".
    std::optional<std::string> capsuleOf(ActionEdges const &edges, int32_t place) {
        auto told = [place](IInspectable const &element) {
            auto framework = element.try_as<xaml::FrameworkElement>();
            return framework && winrt::unbox_value_or<int32_t>(framework.Tag(), -1) == place;
        };
        for (auto const &commands : {edges.leading.PrimaryCommands(), edges.trailing.PrimaryCommands()})
            for (auto const &command : commands) {
                auto contained = command.try_as<controls::AppBarElementContainer>();
                if (!contained) continue;
                if (auto row = capsuleRow(contained)) {
                    for (auto const &child : row.Children())
                        if (told(child)) return "on " + number(static_cast<int32_t>(row.Children().Size()));
                } else if (told(contained)) {
                    return std::string("bare");
                }
            }
        return std::nullopt;
    }

    /// An action's control on the bar - in its container standing alone (`holder`), or on a capsule, its own
    /// holder - read as a bar's button is: its words, picture, whether its words show, whether it can be chosen, its
    /// place, its colors and its shortcut.
    struct ActionControl {
        controls::Control holder;
        controls::Control own;

        controls::Control control() const { return own; }
        winrt::hstring Label() const { return xaml::Automation::AutomationProperties::GetName(own); }
        bool IsEnabled() const { return holder.IsEnabled(); }
        IInspectable Tag() const { return holder.Tag(); }
        xaml::Media::Brush Foreground() const { return own.Foreground(); }
        auto KeyboardAccelerators() const { return own.KeyboardAccelerators(); }
        operator xaml::DependencyObject() const { return own; }

        /// The picture before its words; null for none.
        controls::IconElement Icon() const {
            for (auto const &child : shown().Children())
                if (auto icon = child.try_as<controls::IconElement>()) return icon;
            return nullptr;
        }

        /// Whether its words stand beside its picture, as a bar's button says it.
        controls::CommandBarLabelPosition LabelPosition() const {
            for (auto const &child : shown().Children())
                if (child.try_as<controls::TextBlock>()) return controls::CommandBarLabelPosition::Default;
            return controls::CommandBarLabelPosition::Collapsed;
        }

        controls::StackPanel shown() const {
            return own.as<controls::ContentControl>().Content().as<controls::StackPanel>();
        }
    };

    /// Whether choosing the action destroys something: its words in the critical color its control's style reads.
    bool destroys(xaml::FrameworkElement const &button) { return isDestructive(button, L"AppBarButtonForeground"); }
    bool destroys(ActionControl const &action) {
        return isDestructive(action.control(), composedForeground(action.control()).c_str());
    }

    /// What `said` answers of the action `element` - an action's or a setting's button behind "more", or its
    /// control on the bar; nothing for anything else.
    template <typename Said>
    auto ofAction(IInspectable const &element, Said said)
        -> std::optional<decltype(said(controls::AppBarButton{nullptr}))> {
        if (auto button = element.try_as<controls::AppBarButton>()) return said(button);
        if (auto toggle = element.try_as<controls::AppBarToggleButton>()) return said(toggle);
        if (auto contained = element.try_as<controls::AppBarElementContainer>()) {
            if (capsuleRow(contained)) return std::nullopt;
            return said(ActionControl{contained, contained.Content().as<controls::Control>()});
        }
        if (auto control = element.try_as<controls::Control>();
            control && winrt::unbox_value_or<int32_t>(control.Tag(), -1) >= 0)
            return said(ActionControl{control, control});
        return std::nullopt;
    }

    /// The control of the action `element` on the bar - in its container or on a capsule - and how its holder
    /// stands on the bar; null for a button behind "more".
    std::pair<controls::ContentControl, xaml::VerticalAlignment> composed(IInspectable const &element) {
        if (auto contained = element.try_as<controls::AppBarElementContainer>())
            return {contained.Content().try_as<controls::ContentControl>(), contained.VerticalContentAlignment()};
        if (element.try_as<controls::AppBarButton>() || element.try_as<controls::AppBarToggleButton>()) return {nullptr, {}};
        auto control = element.try_as<controls::ContentControl>();
        auto row = control ? control.Parent().try_as<controls::StackPanel>() : nullptr;
        auto ground = row ? row.Parent().try_as<controls::Border>() : nullptr;
        if (!ground) return {nullptr, {}};
        return {control, ground.VerticalAlignment()};
    }

    /// The control standing for the action `element`: what a container holds, else the element itself.
    IInspectable own(IInspectable const &element) {
        if (auto contained = element.try_as<controls::AppBarElementContainer>()) return contained.Content();
        return element;
    }

    /// How the menu of the action's control `element` opens: by a split button's arrow ("split"), a drop-down
    /// button's click showing its chevron ("arrow"), a button's click ("click") or a long press ("longPress"); empty for none.
    std::string menuOpens(IInspectable const &element) {
        if (element.try_as<controls::SplitButton>()) return "split";
        if (element.try_as<controls::DropDownButton>()) return "arrow";
        auto button = element.try_as<controls::Button>();
        if (!button) return "";
        if (button.Flyout()) return "click";
        return button.ContextFlyout() ? "longPress" : "";
    }

    /// The actions at the leading edge, "|", those at the trailing edge, "|", those behind "more" - each by `said`,
    /// "!" before one that cannot be chosen, `apart` between two groups and `among` between two of one group.
    template <typename Said>
    std::string actions(ActionEdges const &edges, Said said, char const *apart, char const *among) {
        auto listed = [&](auto const &commands) {
            std::string words;
            bool parted = false;
            eachAction(commands, [&](IInspectable const &element, bool partedBefore) {
                parted = parted || partedBefore;
                auto shown = ofAction(element, [&](auto const &button) {
                    return std::string(button.IsEnabled() ? "" : "!") + said(button);
                });
                if (!shown) return;
                if (!words.empty()) words += parted ? apart : among;
                parted = false;
                words += *shown;
            });
            return words;
        };
        return listed(edges.leading.PrimaryCommands()) + "|" + listed(edges.trailing.PrimaryCommands()) + "|"
               + listed(edges.trailing.SecondaryCommands());
    }

    /// The colors of the words of the actions on a bar's two edges, in reading order, apart by ";".
    std::string actionWords(ActionEdges const &edges) {
        std::string colors;
        for (auto const &actions : {edges.leading, edges.trailing})
            eachAction(actions.PrimaryCommands(), [&](IInspectable const &element, bool) {
                if (auto foreground = ofAction(element, [](auto const &button) { return color(button.Foreground()); }))
                    colors += (colors.empty() ? "" : ";") + *foreground;
            });
        return colors;
    }

    /// What a window's chrome holds: its title, its way back, its toggle, its colors, its actions by their labels
    /// ("actions") or by their places, a group apart from the next by a space ("bar"), the colors of the words of
    /// those on it ("actionWords"), and one action's own ("action <place> <what>").
    std::optional<std::string> chrome(controls::TitleBar const &bar, std::string_view what) {
        if (what == "title") return narrow(bar.Title());
        if (what == "back") return flag(bar.IsBackButtonVisible());
        if (what == "paneToggle") return flag(bar.IsPaneToggleButtonVisible());
        if (what == "icon") return winrt::to_string(sourceFile(bar.IconSource()));
        if (what == "background") return groundText(bar.Background());
        if (what == "foreground") return color(bar.Foreground());
        if (what == "actions") return actions(actionEdges(bar), [](auto const &button) { return narrow(button.Label()); }, ";", ";");
        if (what == "bar") {
            return actions(actionEdges(bar), [](auto const &button) {
                return std::to_string(winrt::unbox_value<int32_t>(button.Tag()));
            }, " ", ",");
        }
        // How many lines between groups the bar shows: a separator drawing its line.
        if (what == "barLines") {
            int32_t shown = 0;
            for (auto const &actions : {leadingActions(bar), trailingActions(bar)})
                for (auto const &command : actions.PrimaryCommands())
                    if (auto line = command.try_as<controls::AppBarSeparator>()) {
                        auto solid = line.Foreground().try_as<media::SolidColorBrush>();
                        if (!solid || (solid.Color().A > 0 && solid.Opacity() > 0)) ++shown;
                    }
            return number(shown);
        }
        if (what == "actionWords") return actionWords(actionEdges(bar));
        if (what.starts_with("action ")) {
            auto rest = what.substr(7);
            auto space = rest.find(' ');
            if (space == std::string_view::npos) return std::nullopt;
            auto command = action(bar, std::stoi(std::string(rest.substr(0, space))));
            if (!command) return std::nullopt;
            auto held = rest.substr(space + 1);
            // A setting's state: whether its two-state button stands checked; an action has none.
            if (held == "checked") {
                auto toggle = own(command).try_as<controls::Primitives::ToggleButton>();
                if (!toggle) return std::nullopt;
                return flag(toggle.IsChecked() && toggle.IsChecked().Value());
            }
            if (held == "menuOpens") return menuOpens(own(command));
            if (held == "capsule") return capsuleOf(actionEdges(bar), std::stoi(std::string(rest.substr(0, space))));
            if (held == "width") return number(own(command).as<xaml::FrameworkElement>().Width());
            // A control standing for the action on the bar: the height and the corners of the fill the pointer
            // brings ("hover"); whether it rests with no fill - its own themes name its rest ground -; how it stands
            // on the bar (its own and its holder's vertical alignment); its words' size; and how tall its picture is
            // drawn.
            if (held == "hover" || held == "subtle" || held == "standing" || held == "wordsSize"
                || held == "pictureHeight" || held == "wordsColor") {
                auto [control, holding] = composed(command);
                if (!control) return std::nullopt;
                if (held == "hover") return number(control.Height()) + "," + number(control.CornerRadius().TopLeft);
                if (held == "standing")
                    return number(static_cast<int32_t>(control.VerticalAlignment())) + ","
                        + number(static_cast<int32_t>(holding));
                if (held == "wordsSize" || held == "pictureHeight" || held == "wordsColor") {
                    for (auto const &child : control.Content().as<controls::StackPanel>().Children()) {
                        auto words = child.try_as<controls::TextBlock>();
                        if (words && held == "wordsSize") return number(words.FontSize());
                        // The color its words draw in, as its template's state leaves them.
                        if (words && held == "wordsColor") return color(words.Foreground());
                        auto picture = child.try_as<controls::IconElement>();
                        if (picture && held == "pictureHeight") return number(picture.ActualHeight());
                    }
                    return std::string();
                }
                auto name = composedForeground(control);
                name.replace(name.size() - 10, 10, L"Background");
                return flag(namesThemedBrush(control, name.c_str()));
            }
            return ofAction(command, [&](auto const &button) -> std::optional<std::string> {
                if (held == "icon") return winrt::to_string(iconFile(button.Icon()));
                if (held == "iconOpacity") return button.Icon() ? std::to_string(button.Icon().Opacity()) : std::string();
                if (held == "wordsShown") return flag(button.LabelPosition() != controls::CommandBarLabelPosition::Collapsed);
                if (held == "destructive") return flag(destroys(button));
                if (held == "identifier") return narrow(xaml::Automation::AutomationProperties::GetAutomationId(button));
                if (held == "shortcut") {
                    if (button.KeyboardAccelerators().Size() == 0) return std::string();
                    auto first = button.KeyboardAccelerators().GetAt(0);
                    return std::to_string(static_cast<int32_t>(first.Key())) + ","
                        + std::to_string(static_cast<int32_t>(first.Modifiers()));
                }
                return std::nullopt;
            }).value_or(std::nullopt);
        }
        return std::nullopt;
    }

    /// The accent a control wears where the host tinted it: a bar's or a spinner's color, or the resource its
    /// template takes the accent from.
    std::optional<std::string> tint(IInspectable const &object) {
        if (auto bar = object.try_as<controls::ProgressBar>()) return color(bar.Foreground());
        if (auto ring = object.try_as<controls::ProgressRing>()) return color(ring.Foreground());
        auto toggleButton = winrt::get_class_name(object) == L"Microsoft.UI.Xaml.Controls.Primitives.ToggleButton";
        wchar_t const *key = object.try_as<controls::CheckBox>()      ? L"CheckBoxCheckBackgroundFillChecked"
                             : toggleButton                            ? L"ToggleButtonBackgroundChecked"
                             : object.try_as<controls::ToggleSwitch>() ? L"ToggleSwitchFillOn"
                             : object.try_as<controls::Slider>()       ? L"SliderThumbBackground"
                             : object.try_as<controls::ComboBox>()     ? L"ComboBoxItemPillFillBrush"
                                                                      : nullptr;
        auto element = object.try_as<xaml::FrameworkElement>();
        if (!key || !element) return std::nullopt;
        auto own = ownBrush(element.Resources(), key);
        return own ? color(own) : std::string();
    }

    /// A text box's input scope - a search box's, its template's - as the relay numbers them (`WinUIInputScope`):
    /// its first name, found in the relay's own table of them.
    std::optional<std::string> scope(IInspectable const &object) {
        auto box = object.try_as<controls::TextBox>();
        if (auto search = object.try_as<controls::AutoSuggestBox>()) box = first<controls::TextBox>(search);
        if (!box) return std::nullopt;
        auto given = box.InputScope();
        if (!given || given.Names().Size() == 0) return "0";
        auto name = given.Names().GetAt(0).NameValue();
        for (int32_t index = StateUIInputScopeDefault; index <= StateUIInputScopeUrl; ++index) {
            if (inputScope(index).Names().GetAt(0).NameValue() == name) return number(index);
        }
        return "0";
    }

    /// What a sheet's head shows: its title, and whether it offers the way back and the close button; what its card
    /// stands on; whether it holds a page.
    std::optional<std::string> sheetHead(controls::Grid const &sheet, std::string_view what) {
        auto card = sheet.Children().GetAt(1).as<controls::Border>();
        auto head = card.Child().as<controls::Grid>().Children().GetAt(0).as<controls::Grid>();
        auto shows = [&](uint32_t part) { return flag(head.Children().GetAt(part).Visibility() == xaml::Visibility::Visible); };
        if (what == "title") return narrow(head.Children().GetAt(1).as<controls::TextBlock>().Text());
        if (what == "back") return shows(0);
        if (what == "close") return shows(2);
        if (what == "actions")
            return actions(sheetActionEdges(sheet), [](auto const &button) { return narrow(button.Label()); }, ";", ";");
        if (what == "card") return number(card.ActualWidth()) + "," + number(card.ActualHeight());
        if (what == "page") {
            for (auto const &child : card.Child().as<controls::Grid>().Children())
                if (controls::Grid::GetRow(child.as<xaml::FrameworkElement>()) == 1) return flag(true);
            return flag(false);
        }
        if (what == "background") return groundText(head.Background());
        if (what == "foreground") return color(head.Children().GetAt(1).as<controls::TextBlock>().Foreground());
        if (what == "ground") {
            auto own = card.Background().try_as<media::AcrylicBrush>() ? card.Background()
                                                                       : card.Child().as<controls::Grid>().Background();
            return groundText(own);
        }
        return std::nullopt;
    }

    std::optional<std::string> read(IInspectable const &object, std::string_view what) {
        if (what == "popoverBackground") {
            auto style = object.as<controls::Flyout>().FlyoutPresenterStyle();
            if (!style) return std::string();
            controls::FlyoutPresenter presenter;
            presenter.Style(style);
            return groundText(presenter.Background());
        }
        if (what == "barSearchFocus")
            return flag(namesThemedBrush(object.as<controls::AutoSuggestBox>(), L"TextControlBackgroundFocused"));
        if (what == "tint") return tint(object);
        if (what == "scope") return scope(object);
        if (auto bar = object.try_as<controls::TitleBar>()) return chrome(bar, what);
        if (auto sheet = object.try_as<controls::Grid>();
            sheet && winrt::unbox_value_or<winrt::hstring>(sheet.Tag(), L"") == L"sheet") {
            return sheetHead(sheet, what);
        }
        // How the items of a page's bar at its foot stand in the room its page gives it.
        if (auto foot = object.try_as<controls::Grid>(); foot && what == "fit") return fitIn(footActionEdges(foot), foot);
        // The look a toolbar standing in content wears: its ground, and the colors its actions' words draw in, read
        // as a title bar's "actionWords".
        if (auto foot = object.try_as<controls::Grid>(); foot && what == "toolbarBackground") {
            return groundText(foot.Background());
        }
        if (auto foot = object.try_as<controls::Grid>(); foot && what == "actionWords") {
            return actionWords(footActionEdges(foot));
        }
        // A page's bar at its foot, read as a title bar's "bar".
        if (auto foot = object.try_as<controls::Grid>(); foot && what == "bottomToolbar") {
            return actions(footActionEdges(foot), [](auto const &button) {
                return std::to_string(winrt::unbox_value<int32_t>(button.Tag()));
            }, " ", ",");
        }
        // One action of a page's bar at its foot, read as a title bar's "action <place> capsule".
        if (auto foot = object.try_as<controls::Grid>();
            foot && what.size() > 15 && what.starts_with("action ") && what.ends_with(" capsule")) {
            return capsuleOf(footActionEdges(foot), std::stoi(std::string(what.substr(7, what.size() - 15))));
        }
        // The sidebar's part of the bar on the pane's head, read as a title bar's "bar".
        if (auto split = object.try_as<controls::SplitView>(); split && what == "bar") {
            return actions(paneActionEdges(split), [](auto const &button) {
                return std::to_string(winrt::unbox_value<int32_t>(button.Tag()));
            }, " ", ",");
        }
        // How the items of the sidebar's part of the bar stand in the room the pane gives the head holding them.
        if (auto split = object.try_as<controls::SplitView>(); split && what == "paneFit") {
            auto head = split.Pane().as<controls::Grid>().Children().GetAt(0).as<controls::Grid>();
            return fitIn(paneActionEdges(split), head);
        }
        if (auto split = object.try_as<controls::SplitView>(); split && what == "paneLength") {
            return number(split.OpenPaneLength());
        }
        if (auto split = object.try_as<controls::SplitView>(); split && what == "paneOpen") {
            return flag(split.IsPaneOpen());
        }
        if (auto split = object.try_as<controls::SplitView>(); split && what == "paneBeside") {
            return flag(split.DisplayMode() == controls::SplitViewDisplayMode::Inline);
        }
        if (auto tabs = object.try_as<controls::SelectorBar>()) {
            if (what == "tabs" || what == "tabIcons" || what == "tabIconSizes") {
                std::string words;
                bool first = true;
                for (auto const &item : tabs.Items()) {
                    words += first ? "" : ";";
                    first = false;
                    if (what == "tabs") words += narrow(item.Text());
                    else if (what == "tabIcons") words += winrt::to_string(iconFile(item.Icon()));
                    else if (auto icon = item.Icon())
                        words += number(icon.ActualWidth()) + "x" + number(icon.ActualHeight());
                }
                return words;
            }
            if (what == "selected") {
                uint32_t index = 0;
                auto selected = tabs.SelectedItem() && tabs.Items().IndexOf(tabs.SelectedItem(), index);
                return number(selected ? static_cast<double>(index) : -1);
            }
        }
        if (auto found = button(object, what)) return found;
        if (auto found = toggleButton(object, what)) return found;
        if (auto found = font(object, what)) return found;
        if (auto text = wordsOf(object)) {
            if (auto found = block(text, what)) return found;
        }
        if (auto found = field(object, what)) return found;
        if (auto shape = figureShape(object)) {
            if (auto found = painted(shape, what)) return found;
        }
        if (auto panel = object.try_as<controls::Panel>(); panel && what.rfind("box.", 0) == 0) {
            auto children = panel.Children();
            auto box = children.Size() > 0 ? children.GetAt(0).try_as<shapes::Shape>() : shapes::Shape{nullptr};
            if (!box) return std::string();
            return painted(box, what.substr(4));
        }
        auto pictured = pictureShown(object);
        if (pictured && what == "imagesMet") {
            int32_t met = 0;
            for (auto const &each : object.as<controls::Border>().Child().as<controls::Grid>().Children())
                if (xaml::Automation::AutomationProperties::GetAccessibilityView(each)
                    != xaml::Automation::Peers::AccessibilityView::Raw) ++met;
            return number(met);
        }
        if (auto box = pictured ? pictured.try_as<controls::Viewbox>() : nullptr) {
            if (what == "stretch") return number(static_cast<int32_t>(box.Stretch()));
            if (what == "source") return winrt::to_string(shownName(box.Child()));
        }
        auto image = object.try_as<controls::Image>();
        if (!image && pictured) image = pictured.try_as<controls::Image>();
        if (image) {
            if (what == "stretch") return number(static_cast<int32_t>(image.Stretch()));
            if (what == "source") return narrow(winrt::unbox_value_or<winrt::hstring>(image.Tag(), L""));
            if (what == "pixelsAcross") {
                auto drawing = image.Source().try_as<xaml::Media::Imaging::SvgImageSource>();
                return drawing ? number(drawing.RasterizePixelWidth()) : std::string();
            }
        }
        // The brushes the host wrote into a control's own resources, by their names.
        if (auto bar = object.try_as<controls::MenuBar>(); bar && what == "itemForeground") {
            auto own = ownBrush(bar.Resources(), L"MenuBarItemForeground");
            return own ? color(own) : std::string();
        }
        // The card over a sidebar view's detail - its fill, its edge - as the window's root writes it in the theme
        // the root shows; empty for WinUI's own. The theme's divider, as the application's theme gives it.
        if (auto window = object.try_as<xaml::Window>(); window && (what == "detailCard" || what == "detailEdge")) {
            auto root = window.Content().try_as<xaml::FrameworkElement>();
            if (!root) return std::string();
            auto theme = root.ActualTheme() == xaml::ElementTheme::Light ? L"Light" : L"Dark";
            auto name = what == "detailCard" ? L"NavigationViewContentBackground" : L"NavigationViewContentGridBorderBrush";
            for (auto const &merged : root.Resources().MergedDictionaries()) {
                auto themed = merged.ThemeDictionaries().TryLookup(winrt::box_value(theme));
                auto dictionary = themed ? themed.try_as<xaml::ResourceDictionary>() : nullptr;
                if (auto own = dictionary ? ownBrush(dictionary, name) : nullptr) return color(own);
            }
            return std::string();
        }
        if (auto window = object.try_as<xaml::Window>(); window && what == "divider") {
            auto divider = xaml::Application::Current().Resources().Lookup(
                winrt::box_value(L"DividerStrokeColorDefaultBrush"));
            return color(divider.as<media::Brush>());
        }
        // A pane's ground beside the detail and over it: a color, or "acrylic" with its color and luminosity.
        if (auto split = object.try_as<controls::SplitView>();
            split && (what == "paneBackground" || what == "overlayPaneBackground")) {
            auto place = what == "paneBackground" ? L"StateUIPaneBeside" : L"StateUIPaneOver";
            return groundText(ownBrush(split.Resources(), place));
        }
        if (auto element = object.try_as<xaml::FrameworkElement>(); element && what == "theme") {
            return number(static_cast<int32_t>(element.RequestedTheme()));
        }
        if (auto box = object.try_as<controls::NumberBox>()) {
            if (what == "minimum") return number(box.Minimum());
            if (what == "maximum") return number(box.Maximum());
            if (what == "step") return number(box.SmallChange());
        }
        if (auto picker = object.try_as<controls::ComboBox>()) {
            if (what == "placeholder") return narrow(picker.PlaceholderText());
            if (what == "contentAlignment") return number(static_cast<int32_t>(picker.HorizontalContentAlignment()));
        }
        if (auto picker = object.try_as<controls::CalendarDatePicker>()) {
            if (what == "minimum") return day(picker.MinDate());
            if (what == "maximum") return day(picker.MaxDate());
            if (what == "dateFormat") return narrow(picker.DateFormat());
            if (what == "longDate") {
                winrt::Windows::Globalization::DateTimeFormatting::DateTimeFormatter longDate(L"longdate");
                return flag(picker.DateFormat() == longDate.Patterns().GetAt(0));
            }
        }
        if (auto picker = object.try_as<controls::TimePicker>(); picker && what == "clock") {
            return narrow(picker.ClockIdentifier());
        }
        if (auto scroller = object.try_as<controls::ScrollViewer>()) {
            if (what == "verticalBar") return number(static_cast<int32_t>(scroller.VerticalScrollBarVisibility()));
            if (what == "horizontalBar") return number(static_cast<int32_t>(scroller.HorizontalScrollBarVisibility()));
            if (what == "verticalMode") return number(static_cast<int32_t>(scroller.VerticalScrollMode()));
            if (what == "horizontalMode") return number(static_cast<int32_t>(scroller.HorizontalScrollMode()));
        }
        if (auto control = object.try_as<controls::Control>()) {
            if (what == "background") return color(control.Background());
            if (what == "borderBrush") return color(control.BorderBrush());
            if (what == "borderThickness") return sides(control.BorderThickness());
            if (what == "cornerRadius") return corners(control.CornerRadius());
        }
        if (auto list = object.try_as<controls::ItemsView>(); list && what == "selectionOutline") {
            std::string colors;
            for (auto const &merged : list.Resources().MergedDictionaries()) {
                for (auto theme : {L"Light", L"Dark"}) {
                    auto half = merged.ThemeDictionaries().TryLookup(winrt::box_value(theme));
                    auto dict = half ? half.try_as<xaml::ResourceDictionary>() : nullptr;
                    if (!dict) continue;
                    for (auto name : {L"ItemContainerSelectionVisualBackground", L"ItemContainerSelectionVisualPointerOverBackground",
                                      L"ItemContainerSelectionVisualPressedBackground", L"ItemContainerSelectedInnerBorderBrush"})
                        colors += color(ownBrush(dict, name));
                }
            }
            return colors;
        }
        if (auto border = object.try_as<controls::Border>()) {
            if (what == "background") return groundText(border.Background());
            if (what == "cornerRadius") return corners(border.CornerRadius());
        }
        if (auto held = object.try_as<controls::Grid>(); held && what.rfind("box.", 0) != 0) {
            if (what == "background") return color(held.Background());
            if (what == "cornerRadius") return corners(held.CornerRadius());
        }
        if (auto panel = object.try_as<controls::Panel>(); panel && what == "background") {
            return color(panel.Background());
        }
        if (auto panel = object.try_as<controls::Panel>(); panel && what == "takesEmptySpace") {
            return flag(static_cast<bool>(panel.Background()));
        }
        if (auto element = object.try_as<xaml::FrameworkElement>()) {
            if (what == "automationName") return narrow(xaml::Automation::AutomationProperties::GetName(metOf(object)));
            if (what == "class") return narrow(winrt::get_class_name(object));
            if (what == "flowDirection") return number(static_cast<int32_t>(element.FlowDirection()));
            if (what == "language") return narrow(element.Language());
            if (what == "hitTestable") return flag(element.IsHitTestVisible());
            if (what == "zIndex") return number(controls::Canvas::GetZIndex(element));
            if (what == "clipped") {
                auto visual = xaml::Hosting::ElementCompositionPreview::GetElementVisual(element);
                return flag(static_cast<bool>(element.Clip()) || static_cast<bool>(visual.Clip()));
            }
        }
        return std::nullopt;
    }

    void copy(std::string const &words, char *utf8, int32_t capacity) {
        if (!utf8 || capacity <= 0) return;
        auto length = std::min<size_t>(words.size(), static_cast<size_t>(capacity - 1));
        std::memcpy(utf8, words.data(), length);
        utf8[length] = 0;
    }

    controls::ContentDialog shownDialog(xaml::XamlRoot const &root) {
        for (auto const &popup : media::VisualTreeHelper::GetOpenPopupsForXamlRoot(root))
            if (auto dialog = popup.Child().try_as<controls::ContentDialog>()) return dialog;
        return nullptr;
    }
}

extern "C" int32_t stateui_winui_read(StateUIObjectRef handle, char const *what, char *utf8, int32_t capacity) {
    try {
        IInspectable object{nullptr};
        winrt::copy_from_abi(object, handle);
        auto value = read(object, what ? what : "");
        if (!value) return -1;
        copy(*value, utf8, capacity);
        return static_cast<int32_t>(value->size());
    } catch (...) {
        report("reading an element");
        return -1;
    }
}

extern "C" int32_t stateui_winui_question(StateUIObjectRef handle, char *utf8, int32_t capacity) {
    try {
        auto dialog = shownDialog(as<xaml::UIElement>(handle).XamlRoot());
        if (!dialog) return -1;
        std::string const separator = "\x1f";
        auto title = narrow(winrt::unbox_value_or<winrt::hstring>(dialog.Title(), L""));
        std::string message;
        std::string field = "\x01";
        std::vector<std::string> choices;
        if (auto words = dialog.Content().try_as<controls::TextBlock>()) message = narrow(words.Text());
        if (auto panel = dialog.Content().try_as<controls::StackPanel>()) {
            for (auto const &child : panel.Children()) {
                if (auto words = child.try_as<controls::TextBlock>()) message = narrow(words.Text());
                if (auto box = child.try_as<controls::TextBox>()) field = narrow(box.Text());
                if (auto button = child.try_as<controls::Button>()) {
                    choices.push_back(narrow(winrt::unbox_value_or<winrt::hstring>(button.Content(), L"")));
                }
            }
        }
        auto words = title + separator + message + separator + narrow(dialog.PrimaryButtonText()) + separator +
                     narrow(dialog.CloseButtonText()) + separator + field;
        for (auto const &choice : choices) words += separator + choice;
        copy(words, utf8, capacity);
        return static_cast<int32_t>(words.size());
    } catch (...) {
        report("reading a question");
        return -1;
    }
}

extern "C" int32_t stateui_winui_file_dialog(void) {
    try {
        auto dialog = fileDialog();
        if (!dialog) return -1;
        // A dialog that opens types its file's name in a combo box of its own (cmb13, 1148); one that saves does not.
        return GetDlgItem(dialog, 1148) ? 0 : 1;
    } catch (...) {
        report("reading a file dialog");
        return -1;
    }
}
