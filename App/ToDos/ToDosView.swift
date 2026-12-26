import AufblickCore
import SwiftUI

/// The user's whole list. Today shows its first three.
struct ToDosView: View {
    let model: TodayModel
    /// Set when an idea asked for a to-do: the keyboard is up as soon as the list appears.
    @Binding var isWriting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editing: ToDo.ID?
    @State private var showsDone = false
    @FocusState private var isAdding: Bool

    /// The rows are 44 pt high already, so the list looks like the one on Today.
    private static let rowInsets = EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)

    private var toDos: ToDoList { model.agenda.toDos }

    var body: some View {
        NavigationStack {
            List {
                if !model.savesToDos { Section { notSaved } }
                if toDos.open.isEmpty { empty } else { openToDos }
                if !toDos.done.isEmpty { doneToDos }
            }
            .navigationTitle(Text(.todosTitle))
            .scrollDismissesKeyboard(.interactively)
            .animation(reduceMotion ? nil : .default, value: toDos)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // While a to-do is being edited, a second field above the keyboard would only confuse.
                if !toDos.open.contains(where: { $0.id == editing }) { footer }
            }
        }
        .onAppear {
            guard isWriting else { return }
            isWriting = false
            // The field only takes the focus once it's on screen.
            Task { isAdding = true }
        }
        .onDisappear(perform: model.forgetDeleted)
    }

    private var openToDos: some View {
        Section {
            ForEach(toDos.open) { toDo in
                ToDoRow(toDo: toDo, model: model, editing: $editing)
            }
            .listRowInsets(Self.rowInsets)
            .onDelete { delete($0, of: toDos.open) }
            .onMove(perform: model.moveToDos)
        }
    }

    private var doneToDos: some View {
        Section {
            DisclosureGroup(isExpanded: $showsDone) {
                ForEach(toDos.done) { toDo in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        CheckButton(toDo: toDo) { model.uncheck(toDo.id) }
                        Text(toDo.text)
                            .strikethrough()
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true) // The button says it already.
                    }
                }
                .listRowInsets(Self.rowInsets)
                .onDelete { delete($0, of: toDos.done) }
            } label: {
                Text(.todosDone(count: toDos.done.count))
                    .frame(minHeight: 44)
                    .listRowInsets(Self.rowInsets)
            }
        }
    }

    /// Nothing open is good news, not a gap to fill.
    private var empty: some View {
        VStack(spacing: 8) {
            WaddleView(pose: .friendly)
                .frame(height: 140)
            Text(.todosEmptyTitle)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(.todosEmptyMessage)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var notSaved: some View {
        Label {
            Text(.todosNotSaved)
        } icon: {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(.tint)
        }
        .font(.subheadline)
    }

    /// Always in reach of the thumb, however long the list gets.
    private var footer: some View {
        VStack(spacing: 8) {
            if toDos.canUndoDelete { undo }
            AddToDoField(prompt: .todosAdd, isFocused: $isAdding, staysOpen: true) { model.add($0) }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    /// Stays until the user leaves the list, because nobody should have to hurry.
    private var undo: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
        return layout {
            Text(.todosDeleted)
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: model.undoDelete) {
                Text(.todosUndo)
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityIdentifier("undoDelete")
        }
        .padding(.horizontal, 16)
    }

    private func delete(_ offsets: IndexSet, of shown: [ToDo]) {
        for toDo in offsets.map({ shown[$0] }) { model.delete(toDo.id) }
        AccessibilityNotification.Announcement(String(localized: .todosDeleted)).post()
    }
}

/// An open to-do. A tap on its text edits it in place.
private struct ToDoRow: View {
    let toDo: ToDo
    let model: TodayModel
    @Binding var editing: ToDo.ID?

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            CheckButton(toDo: toDo) {
                save()
                model.check(toDo.id)
            }
            if editing == toDo.id { field } else { text }
        }
    }

    private var text: some View {
        Button {
            draft = toDo.text
            editing = toDo.id
        } label: {
            Text(toDo.text)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(.todosEdit))
        .accessibilityAction(named: Text(.todosMoveUp)) { model.moveToDo(toDo.id, by: -1) }
        .accessibilityAction(named: Text(.todosMoveDown)) { model.moveToDo(toDo.id, by: 1) }
    }

    private var field: some View {
        GrowingTextField(
            label: .todosEdit, text: $draft, isFocused: $isFocused, identifier: "editToDo", onSubmit: save
        )
        .frame(minHeight: 44)
        .onAppear { isFocused = true }
        .onChange(of: isFocused) { _, hasFocus in
            if !hasFocus { save() }
        }
    }

    private func save() {
        guard editing == toDo.id else { return }
        model.rename(toDo.id, to: draft)
        editing = nil
    }
}

#if DEBUG
#Preview("To-dos") { ToDosView(model: DebugScene.makeToday(.many), isWriting: .constant(false)) }
#Preview("Empty") { ToDosView(model: DebugScene.makeToday(), isWriting: .constant(false)) }
#endif
