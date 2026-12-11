import SwiftUI

@main
struct MapsReferenceApp: App {
    var body: some Scene {
        WindowGroup {
            VStack {
                Link("Ferry Building", destination: URL(string: "maps://?ll=37.79550,-122.39370&q=Ferry%20Building")!)
                Link("Coit Tower", destination: URL(string: "maps://?ll=37.80240,-122.40580&q=Coit%20Tower")!)
            }
        }
    }
}
