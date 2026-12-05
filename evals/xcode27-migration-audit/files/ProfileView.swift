import SwiftUI
import CoreLocation

struct RootView: View {
    var body: some View { NavigationStack { ProfileView(initialName: "Ada") } }
}

struct ProfileView: View {
    @State private var name: String = ""
    @State private var city = "Unknown"
    private let geocoder = CLGeocoder()

    init(initialName: String) {
        _name = State(initialValue: initialName)
    }

    var body: some View {
        Form {
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
            Text("City: \(city)")
            Button("Use my location") { locate() }
        }
        .navigationTitle("Profile")
        .statusBarHidden(true)
    }

    private func locate() {
        let location = CLLocation(latitude: 52.52, longitude: 13.40)
        geocoder.reverseGeocodeLocation(location) { placemarks, _ in
            city = placemarks?.first?.locality ?? "Unknown"
        }
    }
}

struct ProfileView_Previews: PreviewProvider {
    static var previews: some View { ProfileView(initialName: "Preview") }
}
