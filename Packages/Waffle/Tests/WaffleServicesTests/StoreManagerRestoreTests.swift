//
//  StoreManagerRestoreTests.swift
//  WaffleServicesTests
//
//  Restore Purchases must report whether Syrup is actually entitled afterwards, not just
//  whether `AppStore.sync()` ran. A sync that succeeds with nothing to restore must not
//  look like a restore (the paywall would dismiss), and must leave an inline message.
//

import Foundation
import StoreKit
import Testing
@testable import WaffleServices

@MainActor
private final class FakeStoreSync: StoreSyncing {
    var syncError: Error?
    var entitled: Bool
    init(entitled: Bool, syncError: Error? = nil) {
        self.entitled = entitled
        self.syncError = syncError
    }
    func sync() async throws { if let syncError { throw syncError } }
    func hasEntitlement(productID: String) async -> Bool { entitled }
}

@MainActor
struct StoreManagerRestoreTests {
    @Test func restoreWithNoPurchaseReportsNothingToRestore() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: false))
        let result = await store.restore()
        #expect(result == .nothingToRestore)
        #expect(store.isPurchased == false)
        #expect(store.errorMessage != nil)
        #expect(store.isLoading == false)
    }

    @Test func restoreWithEntitlementReportsRestored() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: true))
        let result = await store.restore()
        #expect(result == .restored)
        #expect(store.isPurchased)
        #expect(store.errorMessage == nil)
    }

    @Test func restoreSyncFailureReportsFailed() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: false, syncError: URLError(.notConnectedToInternet)))
        let result = await store.restore()
        #expect(result == .failed)
        #expect(store.isPurchased == false)
        #expect(store.errorMessage != nil)
    }

    @Test func restoreFindsAPurchaseEvenWhenTheSyncFails() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: true, syncError: URLError(.notConnectedToInternet)))
        let result = await store.restore()
        #expect(result == .restored)
        #expect(store.isPurchased)
        #expect(store.errorMessage == nil)
    }

    @Test func cancellingTheSignInIsNotAFailure() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: false, syncError: StoreKitError.userCancelled))
        let result = await store.restore()
        #expect(result == .cancelled)
        #expect(store.errorMessage == nil)
        #expect(store.isLoading == false)
        #expect(store.isRestoring == false)
    }

    @Test func entitlementsCountAsResolvedOnlyAfterTheyAreRead() async {
        let store = StoreManager(storeSync: FakeStoreSync(entitled: true))
        #expect(store.hasResolvedEntitlements == false)
        _ = await store.restore()
        #expect(store.hasResolvedEntitlements)
    }
}
