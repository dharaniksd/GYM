import Foundation
import SwiftData

@MainActor
enum SeedData {
    static func insertIfNeeded(into context: ModelContext) {
        let descriptor = FetchDescriptor<Exercise>()
        guard (try? context.fetchCount(descriptor)) == 0 else { return }

        let exercises: [(name: String, muscle: String, equipment: String, instructions: String, videoId: String, imageURL: String)] = [
            (
                "Barbell Back Squat",
                "Quadriceps",
                "Barbell",
                "Stand with the barbell across your upper back. Feet shoulder-width apart. Bend your knees and hips to lower until your thighs are parallel to the floor, then drive back up.",
                "ultWKEGEagU",
                "https://images.unsplash.com/photo-1574680096145-d05b474e2155?w=800"
            ),
            (
                "Bench Press",
                "Chest",
                "Barbell",
                "Lie flat on a bench. Grip the bar just wider than shoulder-width. Lower the bar to your chest with control, then press it back to the start.",
                "SCVCLChPQFY",
                "https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800"
            ),
            (
                "Deadlift",
                "Hamstrings",
                "Barbell",
                "Stand with the bar over your mid-foot. Hinge at the hips, grip the bar, brace your core, and drive through your heels to lift the bar to hip level.",
                "op9kVnSso6Q",
                "https://images.unsplash.com/photo-1517836357463-d25dfeac3438?w=800"
            ),
            (
                "Pull-Up",
                "Back",
                "Bodyweight",
                "Hang from a bar with an overhand grip. Pull your chin above the bar by driving your elbows down and back, then lower with control.",
                "eGo4IYlbE5g",
                "https://images.unsplash.com/photo-1598971639058-fab3c3109a00?w=800"
            ),
            (
                "Overhead Press",
                "Shoulders",
                "Barbell",
                "Stand holding the bar at shoulder height. Press the bar overhead until your arms are fully extended, keeping your core tight.",
                "2yjwXTZQDDI",
                "https://images.unsplash.com/photo-1532029837206-abbe2b7620e3?w=800"
            ),
            (
                "Dumbbell Row",
                "Back",
                "Dumbbell",
                "Brace one hand and knee on a bench. Hold a dumbbell in the other hand, elbow close to the body, and row the weight to your hip.",
                "roCP2WCbZl4",
                "https://images.unsplash.com/photo-1581009137042-c552e485697a?w=800"
            ),
            (
                "Romanian Deadlift",
                "Hamstrings",
                "Barbell",
                "Hold the bar at hip level. Push your hips back while lowering the bar down your legs, keeping your back flat, then drive your hips forward to return.",
                "JCXUYuzwNrM",
                "https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=800"
            ),
            (
                "Incline Dumbbell Press",
                "Chest",
                "Dumbbell",
                "Set a bench to 30–45°. Press dumbbells from shoulder height until your arms are extended, then lower slowly.",
                "8iPEnn-ltC8",
                "https://images.unsplash.com/photo-1571019614242-c5c5dee9f50b?w=800"
            ),
            (
                "Tricep Pushdown",
                "Triceps",
                "Cable",
                "Stand at a cable machine with a rope or bar. Keep your elbows pinned to your sides, press the cable down until your arms are straight, then return slowly.",
                "2-LAMcpzODU",
                "https://images.unsplash.com/photo-1574680178050-55c6a6a96e0a?w=800"
            ),
            (
                "Barbell Curl",
                "Biceps",
                "Barbell",
                "Stand holding a barbell with an underhand grip. Curl the bar to shoulder height by contracting your biceps, then lower with control.",
                "kwG2ipFRgfo",
                "https://images.unsplash.com/photo-1583454110551-21f2fa2afe61?w=800"
            ),
        ]

        for ex in exercises {
            let exercise = Exercise(
                name: ex.name,
                primaryMuscle: ex.muscle,
                equipment: ex.equipment,
                instructions: ex.instructions,
                isUserCreated: false
            )
            context.insert(exercise)

            // External image
            let img = ExerciseMedia(type: .remoteImage, value: ex.imageURL, order: 0)
            img.exercise = exercise
            context.insert(img)

            // YouTube video
            if !ex.videoId.isEmpty {
                let vid = ExerciseMedia(type: .youtubeVideo, value: ex.videoId, order: 1)
                vid.exercise = exercise
                context.insert(vid)
            }
        }

        // Seed Templates
        let pushTemplate = WorkoutTemplate(title: "Push Day", notes: "Chest, shoulders, triceps")
        context.insert(pushTemplate)

        let pullTemplate = WorkoutTemplate(title: "Pull Day", notes: "Back, biceps")
        context.insert(pullTemplate)

        let legTemplate = WorkoutTemplate(title: "Leg Day", notes: "Quads, hamstrings")
        context.insert(legTemplate)

        // Fetch inserted exercises for templates
        let allExercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        func ex(named n: String) -> Exercise? { allExercises.first { $0.name == n } }

        let pushItems: [(String, Int)] = [
            ("Bench Press", 0),
            ("Incline Dumbbell Press", 1),
            ("Overhead Press", 2),
            ("Tricep Pushdown", 3)
        ]
        for (name, order) in pushItems {
            if let exercise = ex(named: name) {
                let item = TemplateItem(order: order, defaultSets: 4, defaultReps: 8)
                item.template = pushTemplate
                item.exercise = exercise
                context.insert(item)
            }
        }

        let pullItems: [(String, Int)] = [
            ("Pull-Up", 0),
            ("Deadlift", 1),
            ("Dumbbell Row", 2),
            ("Barbell Curl", 3)
        ]
        for (name, order) in pullItems {
            if let exercise = ex(named: name) {
                let item = TemplateItem(order: order, defaultSets: 4, defaultReps: 8)
                item.template = pullTemplate
                item.exercise = exercise
                context.insert(item)
            }
        }

        let legItems: [(String, Int)] = [
            ("Barbell Back Squat", 0),
            ("Romanian Deadlift", 1)
        ]
        for (name, order) in legItems {
            if let exercise = ex(named: name) {
                let item = TemplateItem(order: order, defaultSets: 4, defaultReps: 8)
                item.template = legTemplate
                item.exercise = exercise
                context.insert(item)
            }
        }

        try? context.save()
    }
}
