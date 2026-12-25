import SwiftUI

struct PeopleView: View {
    @Environment(LedgerStore.self) private var store

    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                ForEach(store.people) { PersonNameField(person: $0) }
            } header: {
                Text("Names")
            } footer: {
                Text("Type the real name of each person. Both iPhones will show the same names.")
            }
            Section {
                Picker("Owner of this iPhone", selection: $store.ownerId) {
                    ForEach(store.people) { Text($0.name).tag($0.id) }
                }
            } footer: {
                Text("New expenses are paid by the owner, unless you change it.")
            }
        }
        .navigationTitle("People")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PersonNameField: View {
    @Environment(LedgerStore.self) private var store
    let person: Person
    @State private var name: String
    @FocusState private var isFocused: Bool

    init(person: Person) {
        self.person = person
        _name = State(initialValue: person.realName ?? "")
    }

    var body: some View {
        TextField(person.name, text: $name)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .accessibilityIdentifier(person.id)
            .focused($isFocused)
            .onSubmit(save)
            .onChange(of: isFocused) { _, focused in
                if !focused { save() }
            }
            .onDisappear(perform: save)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            name = person.realName ?? ""
            return
        }
        guard trimmed != person.name else { return }
        Task { await store.put(Person(id: person.id, name: trimmed)) }
    }
}

#Preview {
    NavigationStack { PeopleView() }
        .previewStore()
}
