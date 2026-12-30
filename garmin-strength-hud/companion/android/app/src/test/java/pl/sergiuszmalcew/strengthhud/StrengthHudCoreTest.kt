package pl.sergiuszmalcew.strengthhud

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import pl.sergiuszmalcew.strengthhud.core.AppLanguage
import pl.sergiuszmalcew.strengthhud.core.BuiltInCatalog
import pl.sergiuszmalcew.strengthhud.core.CloudSyncClient
import pl.sergiuszmalcew.strengthhud.core.CompletedSetLog
import pl.sergiuszmalcew.strengthhud.core.PlannedExercise
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Engine
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Listener
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Transport
import pl.sergiuszmalcew.strengthhud.core.SyncStatus
import pl.sergiuszmalcew.strengthhud.core.VoiceEventFilter
import pl.sergiuszmalcew.strengthhud.core.VoiceEventPayload
import pl.sergiuszmalcew.strengthhud.core.VoicePhraseBuilder
import pl.sergiuszmalcew.strengthhud.core.WatchPongInfo
import pl.sergiuszmalcew.strengthhud.core.WeightUnitPref
import pl.sergiuszmalcew.strengthhud.core.WorkoutImporter
import pl.sergiuszmalcew.strengthhud.core.WorkoutLog
import pl.sergiuszmalcew.strengthhud.core.WorkoutPlan
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import java.io.File
import java.util.UUID

private class MockAndroidBleTransport : ProtocolV2Transport {
    val sentPayloads = mutableListOf<Map<String, Any>>()
    var shouldSucceed = true

    override fun sendToWatch(payload: Map<String, Any>, callback: (Boolean) -> Unit) {
        sentPayloads.add(payload)
        callback(shouldSucceed)
    }
}

private class MockAndroidProtocolListener : ProtocolV2Listener {
    val statuses = mutableListOf<SyncStatus>()
    val pongs = mutableListOf<WatchPongInfo>()
    val voiceEvents = mutableListOf<VoiceEventPayload>()
    val workoutLogs = mutableListOf<WorkoutLog>()

    override fun onSyncStatusChanged(status: SyncStatus) { statuses.add(status) }
    override fun onPongReceived(pong: WatchPongInfo) { pongs.add(pong) }
    override fun onVoiceEventReceived(event: VoiceEventPayload) { voiceEvents.add(event) }
    override fun onWorkoutLogReceived(log: WorkoutLog) { workoutLogs.add(log) }
}

class StrengthHudCoreTest {

    @Test
    fun testWeightUnitConversionAndFormatting() {
        assertEquals("50 kg", WeightUnitPref.KG.formatWeight(50.0, false))
        assertEquals("17.5 kg", WeightUnitPref.KG.formatWeight(17.5, false))
        assertEquals("Собств.", WeightUnitPref.KG.formatWeight(0.0, true, "ru"))
        assertEquals("Własny", WeightUnitPref.KG.formatWeight(0.0, true, "pl"))
        assertEquals("EG", WeightUnitPref.KG.formatWeight(0.0, true, "de"))
        assertEquals("PC", WeightUnitPref.KG.formatWeight(0.0, true, "es"))
        assertEquals("PDC", WeightUnitPref.KG.formatWeight(0.0, true, "fr"))
        assertEquals("BW", WeightUnitPref.KG.formatWeight(0.0, true, "en"))

        val kg45Lb = WeightUnitPref.LB.displayToKg(45.0)
        assertEquals(45.0, WeightUnitPref.LB.kgToDisplay(kg45Lb), 0.01)
        assertEquals("45 lb", WeightUnitPref.LB.formatWeight(kg45Lb, false))
        assertEquals("220 lb", WeightUnitPref.LB.formatVolume(100.0))
    }

    @Test
    fun testBuiltInCatalogAndStarterTemplates() {
        assertTrue(BuiltInCatalog.exercises.size >= 100)
        assertEquals(BuiltInCatalog.exercises.size, BuiltInCatalog.exercises.map { it.id }.toSet().size)

        for (ex in BuiltInCatalog.exercises) {
            assertTrue(ex.name.isNotBlank())
            assertTrue(ex.localizedName("ru").isNotBlank())
            assertTrue(ex.localizedName("pl").isNotBlank())
        }

        val starters = BuiltInCatalog.starterPlans("en")
        assertEquals(4, starters.size)
        assertTrue(starters.any { p -> p.exercises.any { it.timed } })
        assertTrue(starters.any { p -> p.exercises.any { it.supersetId.isNotEmpty() } })
        assertTrue(starters.any { p -> p.exercises.any { it.warmupSets > 0 } })
        assertTrue(starters.any { p -> p.exercises.any { it.unilateral } })
        assertEquals(2, BuiltInCatalog.extraGalleryTemplates("pl").size)
    }

    @Test
    fun testProtocolV2ChunkedSyncAndRetry() {
        val transport = MockAndroidBleTransport()
        val listener = MockAndroidProtocolListener()
        val engine = ProtocolV2Engine(ackTimeoutMs = 30_000L)
        engine.transport = transport
        engine.listener = listener

        val plans = BuiltInCatalog.starterPlans().take(2)
        val catalog = BuiltInCatalog.exercises.take(20) // 2 chunks (15 + 5)

        engine.startPlanSync(plans, catalog, WeightUnitPref.KG, "en")

        assertEquals(1, transport.sentPayloads.size)
        val syncId = transport.sentPayloads[0]["syncId"] as String
        assertEquals("sync_begin", transport.sentPayloads[0]["type"])

        // ACK seq 0 -> triggers seq 1
        engine.handleIncomingMessage(mapOf("v" to 2, "type" to "ack", "syncId" to syncId, "seq" to 0, "ok" to true))
        assertEquals(2, transport.sentPayloads.size)
        assertEquals("sync_plan", transport.sentPayloads[1]["type"])

        // Reject seq 1 once -> must retry seq 1
        engine.handleIncomingMessage(mapOf("v" to 2, "type" to "ack", "syncId" to syncId, "seq" to 1, "ok" to false, "err" to "busy"))
        assertEquals(3, transport.sentPayloads.size)
        assertEquals(1, transport.sentPayloads[2]["seq"])

        // ACK remaining chunks seq 1..5
        for (seq in 1..5) {
            engine.handleIncomingMessage(mapOf("v" to 2, "type" to "ack", "syncId" to syncId, "seq" to seq, "ok" to true))
        }

        assertEquals(SyncStatus.Completed(2), engine.status)
        assertEquals("sync_end", transport.sentPayloads.last()["type"])
        engine.shutdown()
    }

    @Test
    fun testProtocolV2InboundPongVoiceAndWorkoutLog() {
        val transport = MockAndroidBleTransport()
        val listener = MockAndroidProtocolListener()
        val engine = ProtocolV2Engine()
        engine.transport = transport
        engine.listener = listener

        engine.handleIncomingMessage(mapOf("v" to 2, "type" to "pong", "appVer" to "2.0.0", "planCount" to 4, "pendingLogs" to 2, "unit" to "kg"))
        assertEquals(1, listener.pongs.size)
        assertEquals("request_logs", transport.sentPayloads.last()["type"])

        engine.handleIncomingMessage(
            mapOf("v" to 2, "type" to "voice_event", "event" to "superset_next", "exName" to "Triceps Pushdown", "set" to 2, "sets" to 3)
        )
        assertEquals(1, listener.voiceEvents.size)
        assertEquals("superset_next", listener.voiceEvents[0].event)

        // Legacy v1 fallback
        engine.handleIncomingMessage(mapOf("v" to 1, "type" to "voice_prompt", "event" to "pause", "lang" to "ru-RU", "text" to "Пауза."))
        assertEquals(2, listener.voiceEvents.size)
        assertEquals("Пауза.", listener.voiceEvents[1].legacyText)

        // Workout log -> triggers auto log_ack
        engine.handleIncomingMessage(
            mapOf(
                "v" to 2, "type" to "workout_log", "logId" to "log_777", "planId" to "push_day",
                "title" to "Push", "startedAt" to 1700000000L, "durSec" to 2400,
                "totalSets" to 1, "totalReps" to 10, "totalVolKg" to 600.0,
                "sets" to listOf(
                    mapOf("exId" to "bench_press", "exName" to "Bench Press", "set" to 1, "reps" to 10, "w" to 60.0, "dur" to 35, "rest" to 90)
                )
            )
        )
        assertEquals(1, listener.workoutLogs.size)
        assertEquals("log_ack", transport.sentPayloads.last()["type"])
        assertEquals("log_777", transport.sentPayloads.last()["logId"])
        engine.shutdown()
    }

    @Test
    fun testVoicePhraseBuilderSixLanguages() {
        val rest = VoiceEventPayload(event = "rest_start", setNum = 2, totalSets = 4, restSec = 90)
        val en = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.EN)
        val de = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.DE)
        val es = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.ES)
        val fr = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.FR)
        val pl = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.PL)
        val ru = VoicePhraseBuilder.buildPhrase(rest, AppLanguage.RU)

        assertEquals("en-US", en.bcp47)
        assertTrue(en.text.contains("Set 2 complete"))
        assertEquals("de-DE", de.bcp47)
        assertTrue(de.text.contains("Satz 2 geschafft"))
        assertEquals("es-ES", es.bcp47)
        assertTrue(es.text.contains("Serie 2 completada"))
        assertEquals("fr-FR", fr.bcp47)
        assertTrue(fr.text.contains("Série 2 terminée"))
        assertEquals("pl-PL", pl.bcp47)
        assertTrue(pl.text.contains("Seria 2 zakończona"))
        assertEquals("ru-RU", ru.bcp47)
        assertTrue(ru.text.contains("Подход 2 завершён"))

        val doneLb = VoicePhraseBuilder.buildPhrase(
            VoiceEventPayload(event = "workout_done", totalSets = 12, totalVolumeKg = 1000.0),
            AppLanguage.EN,
            WeightUnitPref.LB
        )
        assertTrue(doneLb.text.contains("2205 pounds"))

        val filter = VoiceEventFilter(restStart = false)
        assertFalse(filter.allows("rest_start"))
        assertTrue(filter.allows("warn_10s"))
    }

    @Test
    fun testWorkoutImporterTextParsing() {
        val text = """
            Push & Core
            Warmup 5 min
            1. Bench Press 4x10 60kg rest 120s
            2. 1-Arm DB Row 3x12 45lb
            A1. Lateral Raise 3х15 8 кг
            A2. Push-Ups 3x20 BW
            Plank Hold 3x60s
            Cooldown 10m
        """.trimIndent()

        val plan = WorkoutImporter.parseText(text)
        assertEquals("Push & Core", plan.title)
        assertEquals(300, plan.warmupSec)
        assertEquals(600, plan.cooldownSec)
        assertEquals(5, plan.exercises.size)
        assertEquals(4, plan.exercises[0].sets)
        assertEquals(120, plan.exercises[0].restSec)
        assertTrue(plan.exercises[1].unilateral)
        assertEquals("A", plan.exercises[2].supersetId)
        assertTrue(plan.exercises[3].bodyweight)
        assertTrue(plan.exercises[4].timed)
        assertEquals(60, plan.exercises[4].targetSec)
    }

    @Test
    fun testWorkoutImporterBinaryFitFile() {
        val body = mutableListOf<Byte>()
        fun addBytes(vararg vals: Int) { vals.forEach { body.add(it.toByte()) } }
        fun addPadded(s: String, len: Int) {
            val b = s.toByteArray(Charsets.UTF_8).take(len - 1)
            body.addAll(b)
            repeat(len - b.size) { body.add(0) }
        }
        fun addLeU32(v: Long) {
            body.add((v and 0xFF).toByte())
            body.add(((v shr 8) and 0xFF).toByte())
            body.add(((v shr 16) and 0xFF).toByte())
            body.add(((v shr 24) and 0xFF).toByte())
        }

        // Def Local 0 = Global 26 (workout)
        addBytes(0x40, 0, 0, 26, 0, 1, 8, 16, 0x07)
        addBytes(0x00); addPadded("Fit Pull Day", 16)

        // Def Local 1 = Global 27 (workout_step)
        addBytes(0x41, 0, 0, 27, 0, 4, 0, 16, 0x07, 1, 1, 0x00, 2, 4, 0x86, 7, 1, 0x00)
        // Step 1: Warmup 5 min
        addBytes(0x01); addPadded("Warmup", 16); addBytes(0); addLeU32(300_000L); addBytes(2)
        // Step 2: Lat Pulldown 12 reps
        addBytes(0x01); addPadded("Lat Pulldown", 16); addBytes(29); addLeU32(12L); addBytes(0)
        // Step 3: Rest 90s
        addBytes(0x01); addPadded("Rest", 16); addBytes(0); addLeU32(90_000L); addBytes(1)

        val header = mutableListOf<Byte>()
        listOf(14, 0x20, 0, 0x08).forEach { header.add(it.toByte()) }
        val sz = body.size.toLong()
        header.add((sz and 0xFF).toByte())
        header.add(((sz shr 8) and 0xFF).toByte())
        header.add(((sz shr 16) and 0xFF).toByte())
        header.add(((sz shr 24) and 0xFF).toByte())
        listOf(0x2E, 0x46, 0x49, 0x54, 0, 0).forEach { header.add(it.toByte()) }

        val fitBytes = (header + body + listOf(0.toByte(), 0.toByte())).toByteArray()
        val plan = WorkoutImporter.parseFitWorkout(fitBytes)

        assertEquals("Fit Pull Day", plan.title)
        assertEquals(300, plan.warmupSec)
        assertEquals(1, plan.exercises.size)
        assertEquals("Lat Pulldown", plan.exercises[0].name)
        assertEquals(12, plan.exercises[0].reps)
        assertEquals(90, plan.exercises[0].restSec)
    }

    @Test
    fun testJsonExportImportAndLegacyV1() {
        val starters = BuiltInCatalog.starterPlans()
        val json = ProtocolV2Engine.exportV2ScheduleJson(starters, BuiltInCatalog.exercises)
        val imported = WorkoutImporter.parseJsonBundle(json)
        assertEquals(starters.size, imported.size)
        assertEquals("A", imported[1].exercises.last().supersetId)

        val legacy = """{"version":1,"catalog":[{"id":"bp","name":"Bench","weight":50}],"days":{"1":{"title":"Day 1","exercises":[{"id":"bp","sets":4,"targetReps":10}]}}}"""
        val legacyPlans = WorkoutImporter.parseJsonBundle(legacy)
        assertEquals(1, legacyPlans.size)
        assertEquals(50.0, legacyPlans[0].exercises[0].weightKg, 0.1)
    }

    @Test
    fun testWorkoutStorePersistenceSmartProgressionAndAnalytics() {
        val tmp = File(System.getProperty("java.io.tmpdir"), "shud_android_${UUID.randomUUID()}.json")
        try {
            val store = WorkoutStore(tmp)
            store.unitPref = WeightUnitPref.KG
            store.smartProgressionEnabled = true
            store.save()

            store.addPlan(
                WorkoutPlan(
                    id = "prog_test",
                    title = "Bench Day",
                    exercises = listOf(
                        PlannedExercise(exerciseId = "bench_press", name = "Bench Press", group = "Chest", sets = 3, reps = 10, weightKg = 60.0),
                        PlannedExercise(exerciseId = "lat_raise", name = "Lateral Raise", group = "Shoulders", sets = 3, reps = 15, weightKg = 10.0),
                        PlannedExercise(exerciseId = "leg_press", name = "Leg Press", group = "Legs", sets = 3, reps = 12, weightKg = 80.0)
                    )
                )
            )

            val sets = (1..3).map { n ->
                CompletedSetLog(
                    exerciseId = "bench_press", exerciseName = "Bench Press",
                    setNumber = n, reps = 10, weightKg = 60.0, durationSec = 35, restBeforeSec = 90
                )
            } + (1..3).map { n ->
                CompletedSetLog(
                    exerciseId = "lat_raise", exerciseName = "Lateral Raise",
                    setNumber = n, reps = 15, weightKg = 10.0, durationSec = 30, restBeforeSec = 60
                )
            } + (1..3).map { n ->
                CompletedSetLog(
                    exerciseId = "leg_press", exerciseName = "Leg Press",
                    setNumber = n, reps = 12, weightKg = 80.0, durationSec = 40, restBeforeSec = 120
                )
            }
            val log = WorkoutLog("log_1", "prog_test", "Bench Day", 1700000000L, 1200, 9, 111, 5130.0, "kg", sets)

            val progressed = store.ingestWorkoutLog(log)
            assertEquals(listOf("Bench Press", "Lateral Raise", "Leg Press"), progressed)
            assertTrue(store.ingestWorkoutLog(log).isEmpty())

            val reloaded = WorkoutStore(tmp)
            val updated = reloaded.plans.first { it.id == "prog_test" }
            assertEquals(62.5, updated.exercises[0].weightKg, 0.05)
            assertEquals(11.0, updated.exercises[1].weightKg, 0.05)
            assertEquals(85.0, updated.exercises[2].weightKg, 0.05)

            val pr = reloaded.personalRecord("bench_press")
            assertNotNull(pr)
            assertEquals(80.0, pr!!.best1RMKg, 0.1)
            assertEquals(1, reloaded.progressSeries("bench_press").size)

            val csvLines = reloaded.exportHistoryCsv().lines()
            assertEquals(10, csvLines.size)
            assertTrue(csvLines[0].contains("est_1rm_kg"))
        } finally {
            tmp.delete()
        }
    }

    @Test
    fun testCloudSyncClientPayloadAndResponse() {
        val starters = BuiltInCatalog.starterPlans()
        val payload = CloudSyncClient.buildUploadPayload(
            plans = starters,
            catalog = BuiltInCatalog.exercises,
            lang = "en",
            existingCode = "K7M2P9",
            editToken = "tok_123"
        )
        assertEquals(2, payload.getInt("version"))
        assertEquals("K7M2P9", payload.getString("code"))
        assertEquals(starters.size, payload.getJSONArray("workouts").length())

        val okJson = """{"code":"K7M2P9","editToken":"tok_123","byteSize":1420,"workoutCount":4,"watchUrl":"https://api.strengthhud.app/v1/sync-bundle/K7M2P9","shareUrl":"https://api.strengthhud.app/?share=K7M2P9","updatedAt":"2026-12-25T19:00:00Z"}"""
        val res = CloudSyncClient.parseUploadResponse(okJson, 200)
        assertTrue(res.isSuccess)
        assertEquals("K7M2P9", res.getOrThrow().code)
        assertEquals(4, res.getOrThrow().workoutCount)

        val errRes = CloudSyncClient.parseUploadResponse("""{"error":"Too large"}""", 400)
        assertTrue(errRes.isFailure)

        val claimPayload = CloudSyncClient.buildPairClaimPayload(pairCode = "k7m-2p9")
        assertEquals("K7M2P9", claimPayload.getString("pairCode"))
        val pairRes = CloudSyncClient.parsePairClaimResponse(
            """{"workspaceId":"ws_abc12345","editToken":"tok_ws","watchId":"garmin_hw_12345678"}""",
            200
        )
        assertTrue(pairRes.isSuccess)
        assertEquals("ws_abc12345", pairRes.getOrThrow().workspaceId)
        assertEquals("garmin_hw_12345678", pairRes.getOrThrow().watchId)

        // QR URL & raw code extraction
        assertEquals("3Z2MTT", CloudSyncClient.extractPairCode("3z2-mtt"))
        assertEquals("3Z2MTT", CloudSyncClient.extractPairCode("https://api.strengthhud.app/p/3Z2MTT"))
        assertEquals("3Z2MTT", CloudSyncClient.extractPairCode("https://api.strengthhud.app/?pair=3Z2MTT"))
        assertEquals("3Z2MTT", CloudSyncClient.extractPairCode("strengthhud-ciq://pair?code=3Z2MTT"))
        assertEquals(null, CloudSyncClient.extractPairCode("https://example.com/nope"))
    }

    @Test
    fun testCloudUrlResolutionAndCategorizedGallery() {
        assertEquals(
            "https://drive.google.com/uc?export=download&id=1AbC_dEf-99",
            WorkoutImporter.resolveCloudDownloadUrl("https://drive.google.com/file/d/1AbC_dEf-99/view?usp=sharing")
        )
        assertEquals(
            "https://drive.google.com/uc?export=download&id=XYZ123",
            WorkoutImporter.resolveCloudDownloadUrl("https://drive.google.com/open?id=XYZ123")
        )
        assertEquals(
            "https://www.dropbox.com/s/abc/plan.json?dl=1",
            WorkoutImporter.resolveCloudDownloadUrl("https://www.dropbox.com/s/abc/plan.json?dl=0")
        )

        val single = WorkoutImporter.parseAutoBytes(
            """{"title":"Quick Push","exercises":[{"id":"bench_press","name":"Bench","sets":4,"reps":8,"weight":70}]}""".toByteArray()
        )
        assertEquals(1, single.size)
        assertEquals("Quick Push", single[0].title)

        val arr = WorkoutImporter.parseJsonBundle(
            """[{"title":"Day A","exercises":[{"id":"bench_press","sets":3,"reps":10}]}]"""
        )
        assertEquals(1, arr.size)
        assertEquals("Day A", arr[0].title)

        val gallery = BuiltInCatalog.galleryTemplates("ru")
        assertTrue(gallery.size >= 12)
        assertEquals(BuiltInCatalog.TemplateCategory.entries.size, gallery.map { it.category }.toSet().size)
    }
}
