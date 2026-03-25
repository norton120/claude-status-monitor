import Cocoa
import UserNotifications

// MARK: - API Models

struct StatusResponse: Decodable {
    let incidents: [Incident]
}

struct Incident: Decodable {
    let id: String
    let name: String
    let status: String
    let impact: String
    let createdAt: String
    let components: [Component]

    enum CodingKeys: String, CodingKey {
        case id, name, status, impact, components
        case createdAt = "created_at"
    }
}

struct Component: Decodable {
    let id: String
    let name: String
    let status: String
}

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var timer: Timer?
    private var seenIncidentIDs: Set<String> = []
    private let seenIDsKey = "SeenIncidentIDs"
    private let pollInterval: TimeInterval = 10
    private let apiURL = URL(string: "https://status.claude.com/api/v2/incidents/unresolved.json")!
    private let statusPageURL = URL(string: "https://status.claude.com/")!

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadSeenIDs()

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                NSLog("Notification authorization error: \(error)")
            }
            if !granted {
                NSLog("Notification permission denied. Please enable in System Settings > Notifications.")
            }
        }

        // Register a notification category so clicks are routed to our delegate
        let category = UNNotificationCategory(
            identifier: "INCIDENT",
            actions: [],
            intentIdentifiers: [],
            options: .customDismissAction
        )
        center.setNotificationCategories([category])

        poll()
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.poll()
        }

        NSLog("Claude Status Monitor started. Polling every \(Int(pollInterval))s.")
    }

    // MARK: - Polling

    private func poll() {
        let task = URLSession.shared.dataTask(with: apiURL) { [weak self] data, response, error in
            guard let self = self else { return }

            if let error = error {
                NSLog("Poll error: \(error.localizedDescription)")
                return
            }

            guard let data = data else {
                NSLog("Poll returned no data")
                return
            }

            do {
                let decoded = try JSONDecoder().decode(StatusResponse.self, from: data)
                self.processIncidents(decoded.incidents)
            } catch {
                NSLog("Decode error: \(error)")
            }
        }
        task.resume()
    }

    private func processIncidents(_ incidents: [Incident]) {
        for incident in incidents {
            guard !seenIncidentIDs.contains(incident.id) else { continue }

            seenIncidentIDs.insert(incident.id)
            saveSeenIDs()
            sendNotification(for: incident)
        }
    }

    // MARK: - Notifications

    private func sendNotification(for incident: Incident) {
        let content = UNMutableNotificationContent()

        let severity = incident.impact.capitalized
        let services = incident.components.map(\.name).joined(separator: ", ")

        content.title = "Claude Outage (\(severity))"
        content.body = services.isEmpty
            ? incident.name
            : "\(services): \(incident.name)"
        content.sound = UNNotificationSound(named: UNNotificationSoundName("event.wav"))
        content.categoryIdentifier = "INCIDENT"
        content.userInfo = ["url": statusPageURL.absoluteString]

        let request = UNNotificationRequest(
            identifier: incident.id,
            content: content,
            trigger: nil // deliver immediately
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                NSLog("Failed to deliver notification: \(error)")
            } else {
                NSLog("Notified: [\(severity)] \(incident.name)")
            }
        }
    }

    // MARK: - Notification delegate (handle clicks)

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        NSWorkspace.shared.open(statusPageURL)
        completionHandler()
    }

    // Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // MARK: - Persistence

    private func loadSeenIDs() {
        if let saved = UserDefaults.standard.stringArray(forKey: seenIDsKey) {
            seenIncidentIDs = Set(saved)
        }
    }

    private func saveSeenIDs() {
        UserDefaults.standard.set(Array(seenIncidentIDs), forKey: seenIDsKey)
    }
}

// MARK: - Entry point

let app = NSApplication.shared
app.setActivationPolicy(.accessory) // no dock icon, no menu bar
let delegate = AppDelegate()
app.delegate = delegate
app.run()
