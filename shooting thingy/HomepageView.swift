
import SwiftUI

struct HomepageView: View {

    @State private var showTraining = false

    @StateObject private var tracker = ExerciseTracker()

    private let beige = Color(red: 0.95, green: 0.92, blue: 0.86)
    private let darkBrown = Color(red: 0.30, green: 0.24, blue: 0.18)
    private let mutedBrown = Color(red: 0.53, green: 0.45, blue: 0.35)
    private let cardBeige = Color(red: 0.90, green: 0.86, blue: 0.78)

    @AppStorage("streak") private var streak = 0
    @AppStorage("lastdate") private var lastActiveDate = ""

    // MARK: - Date

    private var todayString: String {

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        return formatter.string(from: Date())
    }

    private var exerciseDay: Int {

        if lastActiveDate == todayString {
            return max(streak, 1)
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        if let lastDate = formatter.date(from: lastActiveDate),
           Calendar.current.dateComponents(
                [.day],
                from: lastDate,
                to: Date()
           ).day == 1 {

            return streak + 1
        }

        return 1
    }

    private var todayExercises: DailyExercise {

        dailyExercises[min(exerciseDay, 7)] ??
        DailyExercise(
            pushUps: 1,
            gunRaises: 1
        )
    }

    // MARK: - Main View

    var body: some View {

        ZStack {

            beige
                .ignoresSafeArea()

            VStack(spacing: 22) {

                // MARK: Today's Exercises

                VStack(alignment: .leading, spacing: 14) {

                    HStack {

                        Text("TODAY'S EXERCISES")
                            .font(.system(size: 13, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(mutedBrown)

                        Spacer()

                        Text("DAY \(min(exerciseDay, 7))")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(mutedBrown)
                    }

                    exerciseRow(
                        icon: "figure.strengthtraining.traditional",
                        name: "Push-ups",
                        amount: todayExercises.pushUps
                    )

                    exerciseRow(
                        icon: "target",
                        name: "Gun raises",
                        amount: todayExercises.gunRaises
                    )
                }
                .padding(20)
                .background(cardBeige)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .padding(.horizontal, 20)
                .padding(.top, 20)

                // MARK: Streak

                HStack(spacing: 15) {

                    Image(systemName: "flame.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(.orange)

                    VStack(alignment: .leading, spacing: 3) {

                        Text("STREAK")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(mutedBrown)

                        Text("\(streak) days")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(darkBrown)
                    }

                    Spacer()
                }
                .padding(20)
                .background(cardBeige)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .padding(.horizontal, 20)

                Spacer()

                // MARK: Start Training

                Button {

                    tracker.startSession(
                        pushUpTarget: todayExercises.pushUps,
                        gunRaiseTarget: todayExercises.gunRaises
                    )

                    showTraining = true

                } label: {

                    HStack(spacing: 12) {

                        Image(systemName: "target")
                            .font(.system(size: 21, weight: .semibold))

                        Text("Start Training")
                            .font(.system(size: 18, weight: .bold))

                        Spacer()

                        Image(systemName: "arrow.right")
                            .font(.system(size: 17, weight: .semibold))
                    }
                    .foregroundStyle(beige)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
                    .background(darkBrown)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 15)
            }
        }

        // MARK: Training Screen

        .fullScreenCover(isPresented: $showTraining) {

            TrainingView(tracker: tracker) {

                updateStreak()
                showTraining = false
            }
        }
    }

    // MARK: Exercise Row

    private func exerciseRow(
        icon: String,
        name: String,
        amount: Int
    ) -> some View {

        HStack(spacing: 14) {

            Image(systemName: icon)
                .font(.system(size: 21))
                .foregroundStyle(mutedBrown)
                .frame(width: 35)

            Text(name)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(darkBrown)

            Spacer()

            Text("\(amount)×")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(darkBrown)
        }
        .padding(15)
        .background(beige)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    // MARK: Streak Update

    private func updateStreak() {

        let today = Calendar.current.startOfDay(for: .now)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        let todayString = formatter.string(from: today)

        guard lastActiveDate != todayString else {
            return
        }

        if let lastDate = formatter.date(from: lastActiveDate),
           Calendar.current.dateComponents(
                [.day],
                from: lastDate,
                to: today
           ).day == 1 {

            streak += 1

        } else {

            streak = 1
        }

        lastActiveDate = todayString
    }
}

#Preview {
    HomepageView()
}
