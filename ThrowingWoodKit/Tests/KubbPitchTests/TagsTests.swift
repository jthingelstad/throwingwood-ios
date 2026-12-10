import Foundation
import Testing

@testable import KubbPitch

/// Tags (3.0; the web's src/net/tags.js and its tests): one form, "#" and 8 of the
/// alphabet, read wherever the api and the pitch server carry it.
@Suite struct TagsTests {
  @Test func aTagIsReadAsTheWebReadsIt() {
    #expect(Tags.read(" #k7qm3rxt ") == "#K7QM3RXT")
    #expect(Tags.read("K7QM3RXT") == "#K7QM3RXT")
    // too short, too long, a letter not in the alphabet (I, L, O, U, 0, 1), two "#"
    for bad in ["#K7QM3RX", "#K7QM3RXTT", "#K7QM3RXI", "#K7QM3RX0", "##K7QM3RXT", "", "#K7QM 3RXT"] {
      #expect(Tags.read(bad) == nil, "\(bad)")
    }
    #expect(Tags.read(nil) == nil)
    #expect(Tags.alphabet.count == 30)
  }

  @Test func anAddressCarriesTheEightCharacters() {
    #expect(Tags.code("#K7QM3RXT") == "K7QM3RXT")
    #expect(Tags.link("#k7qm3rxt")?.absoluteString == "https://play.throwingwood.com/t/K7QM3RXT")
    #expect(Tags.link(nil) == nil && Tags.link("nope") == nil)
  }

  @Test func theWordsAreTheWebs() {
    #expect(Tags.copy == "COPY" && Tags.copied == "COPIED")
    #expect(Tags.copyLabel("#K7QM3RXT") == "Copy the tag #K7QM3RXT")
    #expect(Tags.copiedFor == .milliseconds(1600))
  }

  @Test func everyAnswerCarriesItsTag() throws {
    let account = try JSONNode.parse(
      ##"{"id":"a1","email":"x@example.com","newsletter":false,"card":null,"tag":"#K7QM3RXT"}"##)
    #expect(Account.read(account)?.tag == "#K7QM3RXT")
    let untagged = try JSONNode.parse(##"{"id":"a1","email":"x@example.com","tag":"#nope"}"##)
    #expect(Account.read(untagged)?.tag == nil)

    let member = try JSONNode.parse(##"{"card":{"signedIn":true,"name":"Salty Moss","tag":"#M4RS8BTQ"}}"##)
    #expect(MemberCard.of(member)?.tag == "#M4RS8BTQ")
    let odd = try JSONNode.parse(##"{"card":{"signedIn":true,"name":"Salty Moss","tag":7}}"##)
    #expect(MemberCard.of(odd)?.tag == nil && MemberCard.of(odd)?.name == "Salty Moss")

    #expect(try PitchCardTests.record(##""tag":"#P2TCH9KV""##).tag == "#P2TCH9KV")
    #expect(try PitchCardTests.record(##""quick":true,"tag":null"##).tag == nil)

    let games = try JSONNode.parse(##"{"games":[{"n":1,"tag":"#G4MEZ7WX"},{"n":2}]}"##)
    #expect(PitchGames.lines(games).map(\.tag) == ["#G4MEZ7WX", nil])
    #expect(PitchGames.checked(PitchGames.lines(games), passes: { _ in false }).first?.tag == "#G4MEZ7WX")

    let reply = ShareReply.read(try JSONNode.parse(##"{"code":"abcdefghjkmn","v":1,"tag":"#SH4R3DXY"}"##))
    #expect(reply.tag == "#SH4R3DXY")
    var share = ShareState()
    share = share.step(.send).step(.answer(reply))
    #expect(share.code == "abcdefghjkmn" && share.tag == "#SH4R3DXY")
  }
}
