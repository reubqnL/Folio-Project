import AppKit
import SwiftUI

/// An NSTextField wrapper so date separators are written into the actual field
/// editor on every keystroke, rather than only appearing after SwiftUI commits
/// editing when focus changes.
struct RoadmapDateTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: text)
        field.placeholderString = placeholder
        field.isEditable = true
        field.isSelectable = true
        field.isBordered = true
        field.isBezeled = true
        field.bezelStyle = .roundedBezel
        field.font = .systemFont(ofSize: NSFont.systemFontSize)
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityLabel(placeholder)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        field.placeholderString = placeholder
        let editorText = (field.currentEditor() as? NSTextView)?.string ?? field.stringValue
        if editorText != text {
            field.stringValue = text
        }
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: RoadmapDateTextField

        init(parent: RoadmapDateTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            let raw = field.stringValue
            let editor = field.currentEditor() as? NSTextView
            let oldCursor = min(editor?.selectedRange.location ?? raw.utf16.count, raw.utf16.count)
            let digitsBeforeCursor = raw.utf16.prefix(oldCursor).reduce(into: 0) { count, unit in
                if (48...57).contains(unit) { count += 1 }
            }
            let formatted = RoadmapDateFormat.editing(raw)
            if formatted != raw {
                field.stringValue = formatted
                let offset = Self.utf16Offset(in: formatted, afterDigits: digitsBeforeCursor)
                editor?.setSelectedRange(NSRange(location: offset, length: 0))
            }
            parent.text = formatted
        }

        private static func utf16Offset(in text: String, afterDigits count: Int) -> Int {
            guard count > 0 else { return 0 }
            var seen = 0
            for (offset, unit) in text.utf16.enumerated() {
                if (48...57).contains(unit) { seen += 1 }
                if seen == count { return offset + 1 }
            }
            return text.utf16.count
        }
    }
}
