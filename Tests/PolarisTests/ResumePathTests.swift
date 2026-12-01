//
//  ResumePathTests.swift
//  Login-form scraping is the part of the flow Polestar can break at any
//  time — these fixtures pin down what each regex is expected to match.
//

import XCTest
@testable import Polaris

final class ResumePathTests: XCTestCase {

    func testCurrentLoginPageActionQuoted() {
        let html = #"<script>var flow = { action: "/as/abc123/resume/as/authorization.ping", other: 1 };</script>"#
        XCTAssertEqual(PolestarAPI.extractResumePath(from: html),
                       "/as/abc123/resume/as/authorization.ping")
    }

    func testPingDotSuffixNotTruncated() {
        // A bare path in text — the fallback pattern must keep ".ping" intact.
        let html = "resume at /as/xY-9_z/resume/as/authorization.ping please"
        XCTAssertEqual(PolestarAPI.extractResumePath(from: html),
                       "/as/xY-9_z/resume/as/authorization.ping")
    }

    func testResumePathAssignment() {
        let html = "var resumePath = '/idp/abc/resume';"
        XCTAssertEqual(PolestarAPI.extractResumePath(from: html), "/idp/abc/resume")
    }

    func testFormActionAttribute() {
        let html = #"<form method="POST" action="/as/form99/resume"><input name="pf.username"></form>"#
        XCTAssertEqual(PolestarAPI.extractResumePath(from: html), "/as/form99/resume")
    }

    func testAbsoluteURLNotMistakenForPath() {
        // `url: "https://…"` matches the first pattern but is not a path;
        // the parser must fall through to the bare-path fallback.
        let html = #"config = { url: "https://polestarid.eu.polestar.com/x" }; go(/as/fall-back/resume)"#
        XCTAssertEqual(PolestarAPI.extractResumePath(from: html), "/as/fall-back/resume")
    }

    func testNoMatchReturnsNil() {
        XCTAssertNil(PolestarAPI.extractResumePath(from: "<html><body>Maintenance</body></html>"))
    }

    // MARK: Keycloak (auth.polestar.com, since November 2026)

    private let keycloakPage = #"""
        <script>const kcContext = {
            "pageId": "login",
            "url": {
                "oauthAction": "\/realms/polestar/login-actions/authenticate",
                "loginAction": "https://auth.polestar.com/realms/polestar/login-actions/authenticate?session_code=abc&execution=29aede89&client_id=volvocars-pingfederate-client&tab_id=mE8G",
            },
        };</script>
        """#

    func testKeycloakLoginAction() {
        XCTAssertEqual(
            PolestarAPI.extractKeycloakLoginAction(from: keycloakPage)?.absoluteString,
            "https://auth.polestar.com/realms/polestar/login-actions/authenticate?session_code=abc&execution=29aede89&client_id=volvocars-pingfederate-client&tab_id=mE8G")
    }

    func testKeycloakLoginActionUnescaped() {
        let html = #""loginAction": "https:\/\/auth.polestar.com\/x?a=1&amp;b=2""#
        XCTAssertEqual(PolestarAPI.extractKeycloakLoginAction(from: html)?.absoluteString,
                       "https://auth.polestar.com/x?a=1&b=2")
    }

    func testKeycloakPageHasNoResumePath() {
        // The page that started failing with "Could not find login form".
        XCTAssertNil(PolestarAPI.extractResumePath(from: keycloakPage))
    }

    func testKeycloakPageId() {
        XCTAssertEqual(PolestarAPI.extractKeycloakPageId(from: keycloakPage), "login")
    }

    func testLegacyPageIsNotKeycloak() {
        let html = #"<script>var flow = { action: "/as/abc123/resume/as/authorization.ping" };</script>"#
        XCTAssertNil(PolestarAPI.extractKeycloakLoginAction(from: html))
    }

    // MARK: Insecure redirects on the way back from Keycloak

    func testPolestarRedirectUpgradedToHTTPS() {
        let url = URL(string: "http://polestarid.eu.polestar.com/sp/abc/cb.openid?code=1&state=2")!
        XCTAssertEqual(PolestarAPI.upgradedToHTTPS(url).absoluteString,
                       "https://polestarid.eu.polestar.com/sp/abc/cb.openid?code=1&state=2")
    }

    func testOtherHostsAndSecureURLsLeftAlone() {
        for raw in ["http://example.com/x", "http://notpolestar.com/x", "https://www.polestar.com/sign-in-callback?code=1"] {
            XCTAssertEqual(PolestarAPI.upgradedToHTTPS(URL(string: raw)!).absoluteString, raw)
        }
    }
}
