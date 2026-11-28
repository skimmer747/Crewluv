//
//  AirportList.swift
//  CrewLuve
//
//  Every airport the Crewluve website knows, from the app's copy of its airport list
//

import Foundation

/// The website's airport list (its `public/data/airports.json`, written by its `scripts/build-airports.mjs`), bundled
/// as `airports.json`: some 9,000 airports by IATA code, where `AirportDataProvider`'s own table has about 300. Each row
/// is `[iata, city, country, latitude, longitude, timeZone]`, with a seventh field, the state, for US airports.
nonisolated enum AirportList {

    /// The app's copy, by IATA code, or none (logged) if it's missing or unreadable.
    static func loadBundled(from bundle: Bundle = .main) -> [String: AirportData] {
        guard let url = bundle.url(forResource: "airports", withExtension: "json") else {
            debugLog("AirportList: airports.json isn't in the bundle")
            return [:]
        }
        do {
            return try airports(from: Data(contentsOf: url))
        } catch {
            debugLog("AirportList: couldn't read airports.json: \(error)")
            return [:]
        }
    }

    /// The airports in `data`, a list in the website's format, by IATA code.
    static func airports(from data: Data) throws -> [String: AirportData] {
        let rows = try JSONDecoder().decode([Row].self, from: data)
        return Dictionary(rows.map { ($0.airport.iata, $0.airport) }) { first, _ in first }
    }

    // MARK: - Rows

    /// One airport: `[iata, city, country, latitude, longitude, timeZone, state?]`.
    private struct Row: Decodable {
        let airport: AirportData

        init(from decoder: Decoder) throws {
            var fields = try decoder.unkeyedContainer()
            let iata = try fields.decode(String.self)
            let city = try fields.decode(String.self)
            let country = try fields.decode(String.self)
            let latitude = try fields.decode(Double.self)
            let longitude = try fields.decode(Double.self)
            // The time zone: the app takes each airport's from CrewLu's legs.
            _ = try fields.decode(String.self)
            let state = try fields.decodeIfPresent(String.self)
            airport = AirportData(iata: iata, city: city, state: state, country: country,
                                  latitude: latitude, longitude: longitude)
        }
    }
}
