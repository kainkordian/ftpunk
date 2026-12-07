import Testing
@testable import FTPunkDevices

@Suite struct DeviceLinksTests {
    @Test func aDroppedTrainerOrPowerMeterIsRetriedAndShowsItsName() {
        for role in [DeviceRole.trainer, .pedals] {
            var links = DeviceLinks()
            #expect(links.state(role) == .disconnected)
            links.connected(role, name: "Assioma DUO", at: 10)
            #expect(links.state(role) == .connected && links.reconnectingName(role) == nil)
            #expect(links.dropped(role, name: "Assioma DUO", at: 20) == .reconnect)
            #expect(links.state(role) == .reconnecting && links.reconnectingName(role) == "Assioma DUO")
            #expect(links.reconnectingRoles == [role])
        }
    }

    @Test func aHeartRateStrapIsRetriedButNeverConnectedDevicesAreNot() {
        var links = DeviceLinks()
        links.connected(.heartRate, name: "Strap", at: 0)
        #expect(links.dropped(.heartRate, name: "Strap", at: 5) == .reconnect)
        #expect(links.state(.heartRate) == .reconnecting && links.reconnectingName(.heartRate) == "Strap")
        #expect(links.connected(.heartRate, name: "Strap", at: 25) == 20)
        // A trainer that never connected failing is an ordinary failure.
        #expect(links.dropped(.trainer, name: nil, at: 6) == .failure)
        #expect(links.attemptFailed(.trainer) == .failure)
        #expect(links.state(.trainer) == .disconnected)
    }

    @Test func theRiderDisconnectingStopsTheAttempt() {
        var links = DeviceLinks()
        links.connected(.pedals, name: "Assioma DUO", at: 0)
        links.dropped(.pedals, name: "Assioma DUO", at: 3)
        links.riderDisconnected(.pedals)
        #expect(links.state(.pedals) == .disconnected && links.reconnectingName(.pedals) == nil && links.reconnectingRoles.isEmpty)
        // Disconnecting a connected device does not leave anything pending either.
        links.connected(.trainer, name: "Suito", at: 0)
        links.riderDisconnected(.trainer)
        #expect(links.state(.trainer) == .disconnected)
    }

    @Test func failedAttemptsKeepReconnectingAndReconnectingReportsHowLongItTook() {
        var links = DeviceLinks()
        links.connected(.pedals, name: "Assioma DUO", at: 100)
        links.dropped(.pedals, name: "Assioma DUO", at: 200)
        #expect(links.attemptFailed(.pedals) == .reconnect)
        #expect(links.dropped(.pedals, name: "Assioma DUO", at: 230) == .reconnect) // a second drop notice changes nothing
        #expect(links.state(.pedals) == .reconnecting)
        #expect(links.connected(.pedals, name: "Assioma DUO", at: 242) == 42)
        #expect(links.state(.pedals) == .connected)
        // An ordinary connection reports no time away.
        #expect(links.connected(.trainer, name: "Suito", at: 300) == nil)
    }

    @Test func bluetoothGoingOffKeepsTheRolesWaitingAndReportsThemOnce() {
        var links = DeviceLinks()
        links.connected(.trainer, name: "Suito", at: 0); links.connected(.pedals, name: "Assioma DUO", at: 0)
        links.connected(.heartRate, name: "Strap", at: 0)
        let lost = links.bluetoothUnavailable(at: 50, names: [.trainer: "Suito", .pedals: "Assioma DUO", .heartRate: "Strap"])
        #expect(Set(lost) == [.trainer, .pedals, .heartRate])
        #expect(links.state(.trainer) == .reconnecting && links.state(.pedals) == .reconnecting)
        #expect(links.state(.heartRate) == .reconnecting)
        // Off again (or a late disconnect callback) adds nothing new.
        #expect(links.bluetoothUnavailable(at: 60, names: [:]).isEmpty)
        #expect(links.dropped(.trainer, name: "Suito", at: 61) == .reconnect)
        #expect(links.connected(.trainer, name: "Suito", at: 80) == 30)
    }

    @Test func eventTextNamesTheDeviceAndHowLongItWasAway() {
        #expect(DeviceEventText.lost(name: "Assioma DUO", reason: "The specified device has disconnected from us.")
                == "Assioma DUO lost: The specified device has disconnected from us.")
        #expect(DeviceEventText.reconnected(name: "Assioma DUO", afterSeconds: 41.6) == "Assioma DUO reconnected after 42 s")
        #expect(DeviceEventText.reconnected(name: "Suito", afterSeconds: -3) == "Suito reconnected after 0 s")
    }
}
