// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A view written in place of another, with no element and no layout of its own: what it holds stands where the
/// scope stands. A modifier written on it is about whichever view it shows - an `.onChanged` watches across the
/// branches of the `if/else` it holds, a sheet stays shown as the branch changes, and what is about a look stands
/// on the view shown.
///
///     ViewScope {
///         if signedIn {
///             Text("Signed in")
///         } else {
///             Button("Sign in").onClicked { signedIn = true }
///         }
///     }
///     .onChanged(signedIn) { changes += 1 }
///
/// It holds one view - an `if/else` is one, two views written one under the other are not - and is built with the
/// view it is written in, as its content cannot be compared. A style names a control, never a scope.
public struct ViewScope<Content: View>: View {
    private let content: Content

    /// A scope of `content`.
    ///
    /// - Parameter content: the view it holds.
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// What it holds.
    public var body: some View {
        content
    }
}
