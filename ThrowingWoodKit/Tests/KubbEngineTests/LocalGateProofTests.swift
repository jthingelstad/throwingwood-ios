import Testing

@Test func deliberatelyFailTheLocalGate() {
    Issue.record("Intentional failure to verify the local-tests commit status")
}
