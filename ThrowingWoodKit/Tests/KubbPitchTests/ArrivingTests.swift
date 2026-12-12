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
    // the web's WELCOME_WORDS and arrivingLine (the Join board)
    #expect(WelcomeWords.title == "Jump in as a guest?" && WelcomeWords.titleSignedIn == "Jump in?")
    #expect(WelcomeWords.join == "PLAY AS GUEST" && WelcomeWords.joinSignedIn == "PLAY")
    #expect(WelcomeWords.why("Kelp Cove") == "Sign in to keep this game, earn badges and follow Kelp Cove.")
    #expect(WelcomeWords.why(nil) == "Sign in to keep this game and earn badges.")
    #expect(WelcomeWords.line(scene: "Beach", pin: true, people: ["Sam"], host: nil) == "Beach · PIN · Sam playing")
    #expect(WelcomeWords.line(scene: "Beach", pin: false, people: [], host: "Sam") == "Beach · Sam's pitch")
    #expect(
      WelcomeWords.line(scene: "Park", pin: false, people: ["Sam", "Kai", "Ola"], host: "Sam")
        == "Park · Sam and 2 more playing")
    #expect(WelcomeWords.line(scene: "Park", pin: false, people: ["Sam", "Kai"], host: nil) == "Park · Sam and Kai playing")
  }
}
