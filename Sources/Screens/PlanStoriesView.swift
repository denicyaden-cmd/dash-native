import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var month = Calendar.current.component(.month, from: Date())
    @State private var data: PlanResponse?
    @State private var loading = false

    private var todayKey: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "dd.MM.yyyy"
        return df.string(from: Date())
    }

    private var isCurrentMonth: Bool {
        let now = Date()
        let year = Calendar.current.component(.year, from: now)
        return month == Calendar.current.component(.month, from: now) && (data?.year ?? year) == year
    }

    private var days: [(key: String, day: PlanDay)] {
        let all = (data?.days ?? [:])
            .sorted { sortKey($0.key) < sortKey($1.key) }
            .map { ($0.key, $0.value) }
        // «План операций» — только на сегодня; другие месяцы можно листать целиком.
        return isCurrentMonth ? all.filter { $0.key == todayKey } : all
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        monthNav
                        if let data, data.ok != true, let error = data.error {
                            Text(error)
                                .font(F.body(13))
                                .foregroundStyle(C.warning)
                                .multilineTextAlignment(.center)
                        }
                        if days.isEmpty && !loading {
                            Text(isCurrentMonth ? "На сегодня операций нет" : "На этот месяц операций нет")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                        ForEach(days, id: \.key) { item in
                            dayCard(item.key, item.day)
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("План операций")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task { await load() }
    }

    private var monthNav: some View {
        HStack(spacing: 8) {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Text("\(Format.monthName(month - 1).capitalized) \(String(data?.year ?? Calendar.current.component(.year, from: Date())))")
                .font(F.body(16, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)

            Button { shift(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func dayCard(_ key: String, _ day: PlanDay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(key)
                    .font(F.body(16, .semibold))
                    .foregroundStyle(C.text)
                Text(day.weekday ?? "")
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
                Spacer()
                let count = (day.theaters ?? []).reduce(0) { $0 + (($1.operations ?? []).count) }
                if count > 0 {
                    Text("\(count) оп.")
                        .font(F.body(11, .medium))
                        .foregroundStyle(C.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(C.blueSoft)
                        .clipShape(Capsule())
                }
            }

            ForEach(day.theaters ?? []) { theater in
                if let operations = theater.operations, !operations.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(theater.name)
                            .font(F.body(12, .medium))
                            .foregroundStyle(C.muted)
                        ForEach(Array(operations.enumerated()), id: \.offset) { _, op in
                            operationRow(op)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(C.border, lineWidth: 1)
        )
    }

    private func operationRow(_ op: PlanOperation) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(op.time ?? op.plannedTime ?? "—")
                .font(F.mono(12, .medium))
                .foregroundStyle(C.primary)
                .frame(width: 44, alignment: .leading)

            VStack(alignment: .leading, spacing: 1) {
                Text(op.patient ?? "—")
                    .font(F.body(14, .medium))
                    .foregroundStyle(C.text)
                if let surgery = op.surgery, !surgery.isEmpty {
                    Text(surgery)
                        .font(F.body(11))
                        .foregroundStyle(C.muted)
                        .lineLimit(2)
                }
                if let room = op.room, !room.isEmpty {
                    Text("каб. \(room)")
                        .font(F.body(10))
                        .foregroundStyle(C.dim)
                }
            }
            Spacer()
            if op.status == "cancel" {
                Text("отмена")
                    .font(F.body(10))
                    .foregroundStyle(C.danger)
            } else if op.status == "success" {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(C.success)
            }
        }
    }

    private func shift(_ delta: Int) {
        var value = month + delta
        if value < 1 { value = 12 }
        if value > 12 { value = 1 }
        month = value
        Task { await load() }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        data = try? await app.api.plan(month: month)
        loading = false
    }

    private func sortKey(_ key: String) -> String {
        let parts = key.split(separator: ".")
        guard parts.count == 3 else { return key }
        return "\(parts[2])\(parts[1])\(parts[0])"
    }
}

// MARK: - Истории операций

struct StoriesView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var month = Calendar.current.component(.month, from: Date())
    @State private var data: StoriesResponse?
    @State private var surgeon: String?
    @State private var loading = false

    private var operations: [StoryOperation] {
        let all = data?.operations ?? []
        guard let surgeon else { return all }
        return all.filter { $0.surgeonKey == surgeon }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 10) {
                        monthNav
                        if let surgeons = data?.surgeons, !surgeons.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    chip(nil, "Все")
                                    ForEach(surgeons, id: \.self) { name in
                                        chip(name, name)
                                    }
                                }
                            }
                        }
                        if let error = data?.error, !error.isEmpty, data?.ok != true {
                            Text("Не удалось загрузить: \(error)")
                                .font(F.body(13))
                                .foregroundStyle(C.warning)
                                .multilineTextAlignment(.center)
                                .padding(.top, 10)
                        }
                        if operations.isEmpty && !loading {
                            Text("Записей нет")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                ForEach(operations) { op in
                                    row(op)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Истории операций")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task { await load() }
    }

    private var monthNav: some View {
        HStack(spacing: 8) {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Text(data?.label ?? Format.monthName(month - 1).capitalized)
                .font(F.body(16, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)

            Button { shift(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func chip(_ value: String?, _ title: String) -> some View {
        Button {
            surgeon = value
        } label: {
            Text(title)
                .font(F.body(12, .medium))
                .foregroundStyle(surgeon == value ? .white : C.muted)
                .padding(.horizontal, 11)
                .frame(height: 30)
                .background(surgeon == value ? C.primary : C.card)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ op: StoryOperation) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(op.date ?? "—")
                    .font(F.mono(12))
                    .foregroundStyle(C.muted)
                if op.cancelled == true {
                    Text("отмена")
                        .font(F.body(10))
                        .foregroundStyle(C.danger)
                }
            }
            .frame(width: 64, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(op.patient ?? "—")
                    .font(F.body(14, .medium))
                    .foregroundStyle(op.cancelled == true ? C.muted : C.text)
                Text(op.operation ?? "")
                    .font(F.body(11))
                    .foregroundStyle(C.muted)
                    .lineLimit(2)
                if let surgeon = op.surgeon, !surgeon.isEmpty {
                    Text(surgeon)
                        .font(F.body(10))
                        .foregroundStyle(C.dim)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5)
        }
    }

    private func shift(_ delta: Int) {
        var value = month + delta
        if value < 1 { value = 12 }
        if value > 12 { value = 1 }
        month = value
        Task { await load() }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        data = try? await app.api.stories(month: month)
        loading = false
    }
}
