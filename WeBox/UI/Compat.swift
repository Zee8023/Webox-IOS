//
//  Compat.swift
//  WeBox for iOS
//
//  iOS 15.4 compatibility shims.
//
//  NavigationStack, LabeledContent, ShareLink and the topBar* toolbar
//  placements are iOS 16/17 APIs. These drop-in types give the same call sites
//  a NavigationView / HStack / UIActivityViewController backed implementation
//  so the deployment target can go down to 15.4.
//

import SwiftUI
import UIKit

// MARK: - Navigation container

/// `NavigationStack` replacement. Forces the stack presentation so iPad does
/// not fall back to the split-view behaviour of a bare `NavigationView`.
struct StackNavigation<Content: View>: View {
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        NavigationView {
            content()
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Label / value row

/// `LabeledContent(_:value:)` replacement for string values.
struct LabeledValue: View {
    private let title: String
    private let value: String

    init(_ title: String, value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
            Spacer(minLength: 8)
            Text(value)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Share sheet

/// `ShareLink(item:)` replacement. Presents `UIActivityViewController`
/// directly from the top-most view controller, because a `.sheet` attached to
/// a `ToolbarItem` does not reliably present on iOS 15.
struct ShareButton<Label: View>: View {
    private let url: URL
    private let label: () -> Label

    init(url: URL, @ViewBuilder label: @escaping () -> Label) {
        self.url = url
        self.label = label
    }

    var body: some View {
        Button(action: present) { label() }
    }

    private func present() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        else { return }

        guard var top = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
                ?? scene.windows.first?.rootViewController
        else { return }

        while let presented = top.presentedViewController {
            top = presented
        }

        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX,
                                        y: top.view.bounds.midY,
                                        width: 0,
                                        height: 0)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
    }
}
