import SwiftUI
import Combine
import CoreLocation
import KadigaramCore
import SixPartsLib

@MainActor
class DashboardViewModel: ObservableObject {
    @Published var vedicTime: VedicTime
    @Published var vedicDate: VedicDate
    @Published var tamilDate: TamilDate?
    @Published var currentDate: Date = Date()
    @Published private(set) var currentLocation: ResolvedLocation

    private let engine: VedicEngineProvider
    private let locationManager: LocationManager
    private let appConfig: AppConfig
    private let astronomicalEngine: AstronomicalEngineProvider
    private var timer: AnyCancellable?

    // Widget update tracking
    private var lastWidgetUpdateLocation: CLLocationCoordinate2D?
    private var lastWidgetLocationName: String?
    private var lastWidgetTimeZone: String?

    init(
        engine: VedicEngineProvider = VedicEngine(),
        locationManager: LocationManager? = nil,
        appConfig: AppConfig = AppConfig(),
        astronomicalEngine: AstronomicalEngineProvider = SolarAstronomicalEngine()
    ) {
        let manager = locationManager ?? LocationManager.shared
        self.engine = engine
        self.locationManager = manager
        self.appConfig = appConfig
        self.astronomicalEngine = astronomicalEngine
        self.currentLocation = LocationResolver.resolve(
            appConfig: appConfig,
            locationManager: manager
        )

        // Initial placeholders are replaced on the first timer update.
        self.vedicTime = VedicTime(nazhigai: 0, vinazhigai: 0, percentElapsed: 0, progressIndicatorAngle: 0.0, sunrise: Date(), sunset: Date(), isDaytime: true)
        self.vedicDate = VedicDate(samvatsara: "year_krodhi", samvatsaraIndex: 38, maasa: "month_margazhi", paksha: .shukla, pakshamIllumination: 0.5, tithi: "tithi_ekadashi", tithiProgress: 0.0, tithiNumber: 11, nakshatra: "nakshatra_multan", nakshatraProgress: 0.0, nakshatraNumber: 16, day: 1, ayana: .uttarayanam)

        setupTimer()
        if appConfig.isManualLocation {
            let manual = appConfig.manualLocation
            manager.setManualLocation(
                latitude: manual.latitude,
                longitude: manual.longitude,
                name: manual.name
            )
        } else {
            manager.requestPermission()
            manager.startLocation()
        }
    }

    func setupTimer() {
        // One update per second is sufficient for the 24-second Vinazhigai display.
        timer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateTime()
            }
    }

    func updateTime() {
        currentDate = UITestHooks.now
        synchronizeLocationManager()

        let resolved = LocationResolver.resolve(
            appConfig: appConfig,
            locationManager: locationManager
        )
        if currentLocation != resolved {
            currentLocation = resolved
        }

        let location = resolved.coordinate
        let timeZone = resolved.timeZone

        vedicTime = engine.calculateVedicTime(
            date: currentDate,
            location: location,
            astronomicalEngine: astronomicalEngine,
            timeZone: timeZone
        )
        tamilDate = SixPartsLib.calculateTamilDate(
            for: currentDate,
            location: location,
            timeZone: timeZone
        )

        Task {
            self.vedicDate = await engine.calculateVedicDate(
                date: currentDate,
                location: location,
                calendarSystem: appConfig.calendarSystem
            )
        }

        if shouldUpdateWidget(
            newLocation: location,
            newName: resolved.name,
            newTimeZone: timeZone.identifier
        ) {
            let result = LocationResult(
                id: resolved.result.id,
                name: resolved.name,
                latitude: location.latitude,
                longitude: location.longitude,
                timeZoneIdentifier: timeZone.identifier
            )
            WidgetDataCache.shared.saveLocation(result)
            lastWidgetUpdateLocation = location
            lastWidgetLocationName = resolved.name
            lastWidgetTimeZone = timeZone.identifier
        }
    }

    private func synchronizeLocationManager() {
        if appConfig.isManualLocation {
            let manual = appConfig.manualLocation
            let coordinate = locationManager.location
            let coordinatesMatch = coordinate?.latitude == manual.latitude
                && coordinate?.longitude == manual.longitude
            if !locationManager.isManual || !coordinatesMatch || locationManager.locationName != manual.name {
                locationManager.setManualLocation(
                    latitude: manual.latitude,
                    longitude: manual.longitude,
                    name: manual.name
                )
            }
        } else if locationManager.isManual {
            locationManager.startLocation()
        }
    }

    private func shouldUpdateWidget(
        newLocation: CLLocationCoordinate2D,
        newName: String,
        newTimeZone: String
    ) -> Bool {
        guard let lastLocation = lastWidgetUpdateLocation,
              let lastName = lastWidgetLocationName,
              let lastTimeZone = lastWidgetTimeZone else { return true }

        if newName != lastName || newTimeZone != lastTimeZone { return true }

        let previous = CLLocation(latitude: lastLocation.latitude, longitude: lastLocation.longitude)
        let current = CLLocation(latitude: newLocation.latitude, longitude: newLocation.longitude)
        return current.distance(from: previous) >= 1_000
    }
}
