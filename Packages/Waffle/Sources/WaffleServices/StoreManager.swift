//
//  StoreManager.swift
//  WaffleServices
//
//  StoreKit 2 wrapper for the one-time Syrup purchase. Conforms to Core's
//  `EntitlementProviding` seam so gating logic tests with a fake instead of StoreKit.
//

import Foundation
import StoreKit
import WaffleCore

/// What a Restore Purchases tap achieved. `AppStore.sync()` succeeding only means the sync ran,
/// so the result is decided by whether Syrup is actually entitled afterwards.
public enum RestoreResult: Equatable, Sendable {
    case restored
    case nothingToRestore
    /// The user backed out of the App Store sign-in. Not a failure: nothing to report.
    case cancelled
    case failed
}

/// The StoreKit calls restore depends on, so the restore outcome is testable without StoreKit.
@MainActor
public protocol StoreSyncing {
    /// Asks the App Store to sync the user's transactions (may prompt for sign-in).
    func sync() async throws
    /// Whether the user holds a verified, unrevoked entitlement to the product.
    func hasEntitlement(productID: String) async -> Bool
}

struct LiveStoreSync: StoreSyncing {
    func sync() async throws { try await AppStore.sync() }

    func hasEntitlement(productID: String) async -> Bool {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == productID, transaction.revocationDate == nil { return true }
        }
        return false
    }
}

@MainActor
@Observable
public final class StoreManager: EntitlementProviding {
    public private(set) var isLoading: Bool = false
    public private(set) var errorMessage: String? = nil
    public private(set) var product: Product? = nil
    public private(set) var isPurchased: Bool = false
    /// False until the App Store has been asked once whether Syrup is owned. `isPurchased`
    /// is false until then, so nothing an owner has may be taken away while this is false.
    public private(set) var hasResolvedEntitlements: Bool = false
    /// True while a restore is in flight (a subset of `isLoading`), so the paywall can show
    /// progress on the button that was tapped.
    public private(set) var isRestoring: Bool = false

    private var updatesTask: Task<Void, Never>?

    private let productID = "syrup_2_99"
    private let storeSync: StoreSyncing

    public init() {
        self.storeSync = LiveStoreSync()
        Task { await self.configure() }
    }

    /// Test seam: a fake sync source, and no StoreKit product loading or transaction observing.
    init(storeSync: StoreSyncing) {
        self.storeSync = storeSync
    }

    private func clearError() { errorMessage = nil }

    // MARK: - Setup and product loading

    public func configure() async {
        startObservingTransactionsIfNeeded()
        await loadProducts()
        await updateEntitlements()
    }

    private func loadProducts() async {
        isLoading = true
        clearError()
        defer { isLoading = false }
        do {
            let products = try await Product.products(for: [productID])
            self.product = products.first
        } catch {
            self.errorMessage = String(localized: "Failed to load products: \(error.localizedDescription)")
        }
    }

    // MARK: - Purchase / Restore

    public func purchase() async -> Bool {
        guard let product else {
            errorMessage = String(localized: "Product not available.")
            return false
        }
        isLoading = true
        clearError()
        defer { isLoading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await updateEntitlements()
                await transaction.finish()
                return true
            case .userCancelled:
                return false
            case .pending:
                // Ask to Buy: the purchase completes later via `Transaction.updates`, so say so
                // instead of leaving the sheet looking like nothing happened.
                errorMessage = String(localized: "Your purchase is waiting for approval.")
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = String(localized: "Purchase failed: \(error.localizedDescription)")
            return false
        }
    }

    /// Syncs with the App Store, then reports whether Syrup is actually entitled. Sets
    /// `errorMessage` for the two unsuccessful outcomes so the paywall can show it inline.
    public func restore() async -> RestoreResult {
        isLoading = true
        isRestoring = true
        clearError()
        defer {
            isLoading = false
            isRestoring = false
        }
        var syncError: (any Error)?
        do {
            try await storeSync.sync()
        } catch {
            syncError = error
        }
        // Read the entitlement whether or not the sync ran: a purchase already known to this
        // device counts even when the App Store could not be reached.
        let entitled = await storeSync.hasEntitlement(productID: productID)
        isPurchased = entitled
        hasResolvedEntitlements = true
        if entitled { return .restored }
        if let syncError {
            if case StoreKitError.userCancelled = syncError { return .cancelled }
            errorMessage = String(localized: "Restore failed: \(syncError.localizedDescription)")
            return .failed
        }
        errorMessage = String(localized: "No earlier purchase was found")
        return .nothingToRestore
    }

    // MARK: - Entitlements

    /// Syrup is Family Sharing-enabled: `Transaction.currentEntitlements` includes
    /// transactions the user owns *and* ones shared by a family organizer
    /// (`ownershipType == .familyShared`), so one pass over it covers both. Revoked
    /// transactions (refunds, a member leaving the family) are excluded by StoreKit, and
    /// `revocationDate` is checked anyway so a revocation observed via `Transaction.updates`
    /// never leaves Syrup enabled.
    private func updateEntitlements() async {
        self.isPurchased = await storeSync.hasEntitlement(productID: productID)
        self.hasResolvedEntitlements = true
    }

    private func startObservingTransactionsIfNeeded() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            guard let self else { return }
            for await result in Transaction.updates {
                // Re-derive from currentEntitlements on every update (purchase, Ask to Buy
                // approval, family share granted, or revocation) rather than trusting the
                // single transaction.
                if case .verified(let transaction) = result {
                    await self.updateEntitlements()
                    await transaction.finish()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw NSError(domain: "StoreManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unverified transaction"])
        case .verified(let safe):
            return safe
        }
    }
}
