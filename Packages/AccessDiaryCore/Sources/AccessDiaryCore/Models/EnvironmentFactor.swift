import Foundation
import SwiftData

@Model
public final class EnvironmentFactor {
    public var id: UUID = UUID()
    public var encounter: Encounter?
    public var kindRaw: String = FactorKind.barrier.rawValue
    public var domainRaw: String = ICFEnvironmentDomain.physicalAccess.rawValue
    public var label: String = ""
    public var supportSourceRaw: String?
    public var dependabilityRaw: String?
    public var detail: String = ""

    public init(
        id: UUID = UUID(),
        encounter: Encounter? = nil,
        kind: FactorKind,
        domain: ICFEnvironmentDomain,
        label: String,
        supportSource: SupportSource? = nil,
        dependability: SupportDependability? = nil,
        detail: String = ""
    ) {
        self.id = id
        self.encounter = encounter
        self.kindRaw = kind.rawValue
        self.domainRaw = domain.rawValue
        self.label = label
        self.supportSourceRaw = supportSource?.rawValue
        let resolvedDependability = dependability ?? supportSource?.defaultDependability
        self.dependabilityRaw = kind == .facilitator ? (resolvedDependability ?? .predictable).rawValue : nil
        self.detail = detail
    }

    public var kind: FactorKind {
        get { FactorKind(rawValue: kindRaw) ?? .barrier }
        set { kindRaw = newValue.rawValue }
    }

    public var domain: ICFEnvironmentDomain {
        get { ICFEnvironmentDomain(rawValue: domainRaw) ?? .physicalAccess }
        set { domainRaw = newValue.rawValue }
    }

    public var supportSource: SupportSource? {
        get { supportSourceRaw.flatMap(SupportSource.init(rawValue:)) }
        set { supportSourceRaw = newValue?.rawValue }
    }

    public var dependability: SupportDependability? {
        get { dependabilityRaw.flatMap(SupportDependability.init(rawValue:)) }
        set { dependabilityRaw = newValue?.rawValue }
    }
}
