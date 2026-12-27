import SwiftUI

@main
struct EzidiKeyboardSetupApp: App {
    var body: some Scene {
        WindowGroup { SetupView() }
    }
}

struct SetupView: View {
    @State private var test = ""
    private let letters = ["𐺜","𐺤","𐺦","𐺍","𐺄","𐺨","𐺣","𐺥","𐺣𐺣","𐺉","𐺂",
                           "𐺀","𐺑","𐺋","𐺟","𐺧","𐺐","𐺝","𐺠","𐺒","𐺕",
                           "𐺏","𐺊","𐺆","𐺇","𐺚","𐺁","𐺢","𐺡","𐺘","𐺗","𐺱"]
    var body: some View {
        NavigationStack {
            List {
                Section("Preloaded Ezidi alphabet") {
                    Text("The 32 previously displayed keys are included in their original order.")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                            Text(letter).font(.title2).frame(maxWidth: .infinity).padding(6)
                                .background(.quaternary).clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                Section("Special marks") {
                    Text("𐺫     𐺬     𐺭").font(.title2)
                }
                Section("Testing") {
                    TextField("Type here to test", text: $test, axis: .vertical)
                    Text("Enable Ezidi Keyboard in Settings → General → Keyboard → Keyboards → Add New Keyboard.")
                    Text("Tap the field, then hold the globe key and choose Ezidi Keyboard.")
                }
            }
            .navigationTitle("Ezidi Keyboard")
        }
    }
}
