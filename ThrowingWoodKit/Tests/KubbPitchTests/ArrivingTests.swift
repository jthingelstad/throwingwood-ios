import Testing

@testable import KubbPitch

/// Arriving (2.1.2, the web's tests/ui/welcome.test.mjs): Join with a code takes the whole
/// code as the host read it out, or the whole link pasted.
@Suite struct ArrivingTests {
  @Test func theWholeCodeHoweverItWasReadOut() {
    #expect(JoinCode.read("k7q2 xbm4 9hft") == "k7q2xbm49hft")
    #expect(JoinCode.read("  K7Q2-XBM4-9HFT ") == "k7q2xbm49hft")
    #expect(JoinCode.read("k7q2xbm49hft") == "k7q2xbm49hft")
  }
  @Test func aPastedLinkTheCodeAfterP() {
    #expect(JoinCode.read("https://play.throwingwood.com/p/k7q2xbm49hft") == "k7q2xbm49hft")
    #expect(
      JoinCode.read("Join me! https://play.throwingwood.com/p/k7q2xbm49hft?observe=1#3") == "k7q2xbm49hft")
    #expect(JoinCode.read("throwingwood.com/p/k7q2xbm49hft/") == "k7q2xbm49hft")
  }
  @Test func anythingElseIsNoCode() {
    for t in [
      "", "   ", "k7q2", "hello there", "k7q2 xbm4 9hf0", "https://play.throwingwood.com/",
      "https://play.throwingwood.com/p/",
    ] {
      #expect(JoinCode.read(t) == nil, "\(t)")
    }
  }
  @Test func theWords() {
    #expect(JoinWords.title == "Join with a code")
    #expect(JoinWords.found("k7q2xbm49hft") == "Pitch K7Q2XBM49HFT")
    #expect(WelcomeWords.invitedKicker("Snow") == "YOU'RE INVITED · SNOW")
    #expect(WelcomeWords.asked("Brave Birch") == "Brave Birch asked you to throw wood on their pitch.")
    #expect(WelcomeWords.title(pitch: "Frosty Lantern", host: "Brave Birch") == "Frosty Lantern")
    #expect(WelcomeWords.title(pitch: nil, host: "Brave Birch") == "Brave Birch invited you to a game of kubb")
    #expect(WelcomeWords.title(pitch: nil, host: nil) == "You’re invited to a game of kubb")
    #expect(WelcomeWords.askedLine(pitch: nil, host: "Brave Birch") == nil)
  }
}
