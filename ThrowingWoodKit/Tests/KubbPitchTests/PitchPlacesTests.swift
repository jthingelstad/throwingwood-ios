import Foundation
import Testing

@testable import KubbPitch

/// Pitch places and Pitches near me (2.1; backend/api/API.md "Pitch places" and
/// "Pitches near me"): a point to 0.01 degree, the maker's proof, the api's calls.
@Suite @MainActor struct PitchPlacesTests {
  let base = URL(string: "http://127.0.0.1:8798/api/")!

  @Test func aPointIsRoundedToAHundredthAndKeptInTheWorld() throws {
    let p = try #require(PitchPoint(lat: 44.98765, lon: -93.26543))
    #expect(p.lat == 44.99 && p.lon == -93.27)
    #expect(p.query.map(\.value) == ["44.99", "-93.27"])
    #expect(PitchPoint(lat: 91, lon: 0) == nil && PitchPoint(lat: 0, lon: -181) == nil)
    #expect(PitchPoint(lat: .nan, lon: 0) == nil)
    let city = try #require(
      AccountCity.read(
        JSONNode.parse(#"{"name":"Saint Paul","region":"Minnesota","country":"United States","lat":44.9,"lon":-93.1}"#)))
    #expect(city.point == PitchPoint(lat: 44.9, lon: -93.1))
  }

  /// The same proof the web's `makerProof` and the api's make (sha256 hex of
  /// `throwing-wood maker <code> <key>`).
  @Test func theMakersProofIsTheWebs() {
    #expect(
      PitchClient.makerProof(code: "abcdefghjkmn", key: "k3y-of-the-member")
        == "be071a6668f2be66aa478c16c8977658038c6a8ef21963e48d50c5d7b2d06b1f")
  }

  @Test func aPlaceIsReadSetAndSearched() async throws {
    let fake = FakeAccountAPI()
    fake.answers["GET /api/pitch/abcdefghjkmn/place"] = .init(status: 404, body: #"{"error":"no-place","message":"No."}"#)
    fake.answers["PUT /api/pitch/abcdefghjkmn/place"] = .init(
      body:
        #"{"place":{"code":"abcdefghjkmn","name":"Kelp Cove","scene":"beach","point":{"lat":44.99,"lon":-93.27},"listed":true,"regulars":2,"games":5,"last":null,"mine":true}}"#
    )
    fake.answers["GET /api/pitches/near"] = .init(
      body:
        #"{"pitches":[{"code":"abcdefghjkmn","name":"Kelp Cove","scene":"beach","km":3,"regulars":1,"games":1,"last":null},{"code":"BAD"}]}"#
    )
    let api = AccountAPI(base: base, appVersion: "2.1.0", session: MemoryAccountSession(), fetch: fake.fetch)
    #expect(try await api.place(code: "abcdefghjkmn") == nil, "no place yet")
    let point = try #require(PitchPoint(lat: 44.99, lon: -93.27))
    let place = try #require(
      try await api.setPlace(
        code: "abcdefghjkmn", name: "Kelp Cove", scene: "beach", point: point, listed: true, proof: "abc"))
    #expect(place.mine && place.listed && place.point == point)
    #expect(PlaceWords.line(place) == "Kelp Cove")
    #expect(PlaceWords.line(nil) == "No place yet.")
    // a place on a pitch with no typed name goes by its tag, never "No place yet."
    let unnamed = PitchPlace.read(
      try JSONNode.parse(##"{"name":null,"tag":"#K7M2QX9P","point":{"lat":46.78,"lon":-92.1},"listed":true}"##))
    #expect(unnamed != nil)
    #expect(PlaceWords.line(unnamed) == "#K7M2QX9P")
    let sent = try fake.body(1)
    #expect(sent["point"]?["lat"]?.double == 44.99 && sent["point"]?["lon"]?.double == -93.27)
    #expect(sent["proof"]?.string == "abc" && sent["listed"]?.bool == true && sent["town"] == nil)
    let near = try await api.near(point)
    #expect(near.map(\.code) == ["abcdefghjkmn"])
    #expect(PlaceWords.nearLine(near[0]) == "3 km · 1 regular · 1 game")
    let asked = try #require(URLComponents(url: fake.requests[2].url!, resolvingAgainstBaseURL: false))
    #expect(asked.queryItems?.map(\.name) == ["lat", "lon"])
    _ = try await api.near(nil)
    #expect(fake.requests[3].url?.query == nil, "no point: the card's city")
  }

  /// Who can find it (the web's tests/ui/visibility.test.mjs).
  @Test func whoCanFindIt() throws {
    #expect(PitchVisibility.allCases.map(\.words) == ["Invite only", "Open", "Open, nearby"])
    #expect(PlaceWords.visTitle == "Who can find it")
    let listed = try #require(
      PitchPlace.read(try JSONNode.parse(#"{"name":"Kelp Cove","listed":true}"#)))
    let unlisted = try #require(
      PitchPlace.read(try JSONNode.parse(#"{"name":"Kelp Cove","listed":false}"#)))
    #expect(PitchVisibility.of(open: false, place: nil) == .invite)
    // invite only wins over a listing left behind: nobody can join from near me
    #expect(PitchVisibility.of(open: false, place: listed) == .invite)
    #expect(PitchVisibility.of(open: true, place: nil) == .open)
    #expect(PitchVisibility.of(open: true, place: unlisted) == .open)
    #expect(PitchVisibility.of(open: true, place: listed) == .nearby)
  }
}
