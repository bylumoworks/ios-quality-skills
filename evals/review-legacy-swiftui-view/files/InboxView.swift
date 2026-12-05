import SwiftUI
import Combine

class InboxModel: ObservableObject {
    @Published var messages: [Message] = []
    @Published var isLoading = false

    func load() {
        isLoading = true
        DispatchQueue.global().async {
            let data = try! Data(contentsOf: URL(string: "https://example.com/inbox.json")!)
            let decoded = try! JSONDecoder().decode([Message].self, from: data)
            DispatchQueue.main.async {
                self.messages = decoded
                self.isLoading = false
            }
        }
    }

    func delete(_ message: Message) {
        messages.removeAll { $0.id == message.id }
    }
}

struct Message: Identifiable, Codable {
    let id: UUID
    let sender: String
    let subject: String
    let date: Date
    let isUnread: Bool
}

struct InboxView: View {
    @StateObject var model = InboxModel()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(model.messages) { message in
                        HStack {
                            Circle()
                                .fill(message.isUnread ? Color.blue : Color.clear)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading) {
                                Text(message.sender)
                                    .font(.system(size: 16, weight: .bold))
                                Text(message.subject)
                                    .font(.system(size: 13))
                                    .foregroundColor(.gray)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("\(message.date)")
                                .font(.system(size: 11))
                        }
                        .padding(.vertical, 6)
                        .onLongPressGesture {
                            model.delete(message)
                        }
                    }
                }
                .padding()
            }
            .navigationBarTitle("Inbox")
            .navigationBarItems(trailing:
                Button(action: { model.load() }) {
                    Image(systemName: "arrow.clockwise")
                }
            )
            .onAppear { model.load() }
        }
    }
}

struct InboxView_Previews: PreviewProvider {
    static var previews: some View { InboxView() }
}
