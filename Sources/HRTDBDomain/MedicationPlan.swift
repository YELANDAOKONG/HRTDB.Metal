import Foundation

public struct MedicationPlan: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var name: String
  public var startsOn: LocalDate
  public var endsOn: LocalDate?
  public var doses: [PlanDose]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    name: String,
    startsOn: LocalDate,
    endsOn: LocalDate? = nil,
    doses: [PlanDose] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.name = name
    self.startsOn = startsOn
    self.endsOn = endsOn
    self.doses = doses
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case name = "Name"
    case startsOn = "StartsOn"
    case endsOn = "EndsOn"
    case doses = "Doses"
  }
}
extension MedicationPlan {
  public func occurrences(on day: LocalDate) throws -> [ScheduledDose] {
    guard archivedAt == nil, day >= startsOn, day <= endsOn ?? day else { return [] }
    var result: [ScheduledDose] = []
    for item in doses where item.archivedAt == nil {
      for at in try item.instants(on: day, start: startsOn) {
        result.append(
          .init(profileId: profileId, planDoseId: item.id, scheduledAt: at, dose: item.dose))
      }
    }
    return result.sorted {
      ($0.scheduledAt, $0.planDoseId.uuidString) < ($1.scheduledAt, $1.planDoseId.uuidString)
    }
  }
}

extension PlanDose {
  public var hasValidRecurrence: Bool {
    if let effectiveFrom, let effectiveThrough, effectiveThrough < effectiveFrom { return false }
    switch recurrence {
    case .calendar:
      return anchorAt == nil && interval == nil && intervalDays > 0
        && Set(weekdays).count == weekdays.count
    case .fixedInterval:
      return anchorAt != nil && (interval?.ticks ?? 0) >= 600_000_000 && weekdays.isEmpty
        && utcTime == .midnight && intervalDays == 1
    }
  }
  fileprivate func instants(on day: LocalDate, start: LocalDate) throws -> [Instant] {
    guard hasValidRecurrence else { throw HRTError.invalidDose }
    guard day >= effectiveFrom ?? start, day <= effectiveThrough ?? day else { return [] }
    if let anchorAt, let step = interval?.ticks {
      let midnight = Instant(date: day, time: .midnight).ticks
      var offset = anchorAt.ticks - midnight
      if offset < 0 { offset = (step - (-offset % step)) % step }
      var result: [Instant] = []
      while offset < Instant.day {
        result.append(Instant(ticks: midnight + offset))
        guard step < Instant.day - offset else { break }
        offset += step
      }
      return result
    }
    let anchor = effectiveFrom ?? start
    guard (day.dayNumber - anchor.dayNumber) % Int(intervalDays) == 0,
      weekdays.isEmpty || weekdays.contains(day.weekday)
    else { return [] }
    return [Instant(date: day, time: utcTime)]
  }
}

extension MedicationTemplate {
  public func makePlanDose(planId: UUID) -> PlanDose { .init(planId: planId, dose: dose) }
}
