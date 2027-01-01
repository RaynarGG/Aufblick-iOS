import AufblickCore
import SwiftUI

/// The user's own list. Today only shows its first open to-do, or the one the user picked for after a session.
struct ToDosView: View {
    let model: TodayModel
    /// Set when an idea asked for a to-do: the keyboard is up as soon as the list appears.
    @Binding var isWriting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: ToDo.ID?
    /// The latest new one. The list scrolls to it.
    @State private var added: ToDo.ID?
    @State private var showsDone = false
    @FocusState private var isAdding: Bool

    /// The rows are 44 pt high already, so the list looks like the ideas on Today.
    private static let rowInsets = EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)

    private var toDos: ToDoList { model.agenda.toDos }

    var body: some View {
        NavigationStack {
            ScrollViewReader { list in
                List {
                    if let trouble = model.toDoTrouble {
                        Section {
                            ListNotice(trouble == .unreadable ? .todosUnreadable : .todosNotSaved, identifier: "toDoNotice")
                        }
                    }
                    if !toDos.open.isEmpty {
                        openToDos
                    } else if model.toDoTrouble != .unreadable {
                        empty
                    }
                    if !toDos.done.isEmpty { doneToDos }
                }
                .navigationTitle(Text(.todosTitle))
                .scrollDismissesKeyboard(.interactively)
                .animation(reduceMotion ? nil : .default, value: toDos)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // While a to-do is being edited, a second field above the keyboard would only confuse.
                    if !toDos.open.contains(where: { $0.id == editing }) { footer }
                }
                .onChange(of: added) { _, added in
                    guard let added else { return }
                    withAnimation(reduceMotion ? nil : .default) { list.scrollTo(added, anchor: .bottom) }
                }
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
            .onDelete { delete($0, of: toDos.open) }
            .onMove(perform: model.moveToDos)
            .listRowInsets(Self.rowInsets)
        }
    }

    private var doneToDos: some View {
        Section {
            DisclosureGroup(isExpanded: $showsDone) {
                ForEach(toDos.done) { toDo in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        CheckButton(title: toDo.text, isDone: true) { model.uncheck(toDo.id) }
                        Text(toDo.text)
                            .strikethrough()
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true) // The button says it already.
                    }
                }
                .onDelete { delete($0, of: toDos.done) }
                .listRowInsets(Self.rowInsets)
            } label: {
                Text(.todosDone(count: toDos.done.count))
                    .frame(minHeight: 44)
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

    /// Always in reach of the thumb, however long the list gets.
    private var footer: some View {
        VStack(spacing: 8) {
            if toDos.canUndoDelete {
                UndoRow(.todosDeleted, identifier: "undoDelete", action: model.undoDelete)
                    .padding(.horizontal, 16)
            }
            AddField(.todosAdd, identifier: "addToDo", isFocused: $isAdding, onAdd: add)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    private func add(_ text: String) {
        model.add(text)
        // Whoever is editing another one by now wants to see that one.
        if editing == nil { added = toDos.open.last?.id }
        AccessibilityNotification.Announcement(String(localized: .todosAdded)).post()
    }

    private func delete(_ offsets: IndexSet, of shown: [ToDo]) {
        for toDo in offsets.map({ shown[$0] }) {
            // Otherwise it would come back as an open field after Undo.
            if editing == toDo.id { editing = nil }
            model.delete(toDo.id)
        }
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
            CheckButton(title: toDo.text, isDone: false) {
                save(draft)
                model.check(toDo.id)
            }
            if editing == toDo.id { field } else { text }
        }
        .onChange(of: editing) { old, new in
            // Someone tapped another one, so `save` is too late for this one.
            if old == toDo.id, new != nil { model.rename(toDo.id, to: draft) }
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
        .accessibilityAction(named: Text(.todosMoveUp)) { move(by: -1) }
        .accessibilityAction(named: Text(.todosMoveDown)) { move(by: 1) }
    }

    /// Only VoiceOver uses this, and it would say nothing about the new place. At either end it says where the to-do still is.
    private func move(by steps: Int) {
        model.moveToDo(toDo.id, by: steps)
        let toDos = model.agenda.toDos
        if let place = toDos.place(of: toDo.id) { announce(.todosPlace(place: place, count: toDos.open.count)) }
    }

    private var field: some View {
        GrowingTextField(
            label: .todosEdit, text: $draft, isFocused: $isFocused, identifier: "editToDo",
            onSubmit: save, onLeave: { save(draft) }
        )
        .frame(minHeight: 44)
        .onAppear { isFocused = true }
    }

    private func save(_ text: String) {
        guard editing == toDo.id else { return }
        model.rename(toDo.id, to: text)
        editing = nil
    }
}

#if DEBUG
#Preview("To-dos") { ToDosView(model: DebugScene.makeToday(.many), isWriting: .constant(false)) }
#Preview("Empty") { ToDosView(model: DebugScene.makeToday(), isWriting: .constant(false)) }
#endif
