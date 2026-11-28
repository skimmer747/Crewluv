//
//  AirportListTests.swift
//  CrewluvTests
//
//  Airports outside the app's own table come from the website's list, bundled as airports.json: while the table alone
//  was asked, the trip map dropped every leg to or from an airport it didn't have, like Sydney.
//

import Foundation
import Testing
@testable import Crewluv

@MainActor
struct AirportListTests {

    private let provider = AirportDataProvider.shared

    // MARK: - Reading the list

    @Test func test_airportsFromData_rowsWithAndWithoutAState_readEachField() throws {
        let data = Data("""
        [["SYD","Sydney","Australia",-33.9461,151.1772,"Australia/Sydney"],
         ["OGG","Kahului","USA",20.8986,-156.4305,"Pacific/Honolulu","HI"]]
        """.utf8)

        let airports = try AirportList.airports(from: data)

        let sydney = try #require(airports["SYD"])
        #expect(sydney.iata == "SYD")
        #expect(sydney.city == "Sydney")
        #expect(sydney.country == "Australia")
        #expect(sydney.state == nil)
        #expect(sydney.latitude == -33.9461)
        #expect(sydney.longitude == 151.1772)
        #expect(airports["OGG"]?.state == "HI")
    }

    // MARK: - Looking up a code

    @Test func test_airportInfoForIataCode_codeOutsideTheTable_comesFromTheBundledList() throws {
        let sydney = try #require(provider.airportInfo(forIataCode: "SYD"))

        #expect(sydney.city == "Sydney")
        #expect(sydney.country == "Australia")
        #expect(sydney.state == nil)
        #expect((-34.1 ... -33.8).contains(sydney.latitude))
        #expect((151.0 ... 151.3).contains(sydney.longitude))
    }

    @Test func test_airportInfoForIataCode_usCodeOutsideTheTable_carriesItsState() {
        let kahului = provider.airportInfo(forIataCode: "OGG")

        #expect(kahului?.city == "Kahului")
        #expect(kahului?.state == "HI")
        #expect(kahului?.country == "USA")
    }

    @Test func test_airportInfoForIataCode_lowercaseCodeOutsideTheTable_isFound() {
        #expect(provider.airportInfo(forIataCode: "syd")?.iata == "SYD")
    }

    @Test func test_airportInfoForIataCode_codeNoListHas_isNil() {
        #expect(provider.airportInfo(forIataCode: "ZZZ") == nil)
    }
}
