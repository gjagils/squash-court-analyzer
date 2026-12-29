package com.squashanalyzer.android

import android.app.Application
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import androidx.room.withTransaction
import androidx.lifecycle.lifecycleScope
import squash.analyzer.core.AppUsage
import squash.analyzer.core.Features
import squash.analyzer.core.DeviceProfile
import squash.analyzer.core.TesterUnlock
import squash.analyzer.core.ResultCard
import kotlinx.coroutines.withContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import androidx.activity.compose.setContent
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.MaterialTheme
import androidx.activity.enableEdgeToEdge
import androidx.activity.SystemBarStyle
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import skip.foundation.ProcessInfo
import skip.ui.ColorScheme
import skip.ui.ComposeContext
import skip.ui.PresentationRoot
import skip.ui.UIApplication
import squash.analyzer.core.CardInbox
import squash.analyzer.core.LeagueTeamFetcher
import squash.analyzer.core.TeamLiveSync
import skip.foundation.URL
import squash.analyzer.core.AICoachClient
import squash.analyzer.core.LiveShare
import squash.analyzer.core.AccountClaimLink
import squash.analyzer.core.AccountEndpoints
import squash.analyzer.core.AccountOutbox
import squash.analyzer.core.AccountSync
import squash.analyzer.core.PlayerAccount
import com.squashanalyzer.android.aicoach.KeystoreAccountSecrets
import squash.analyzer.core.TeamLive
import squash.analyzer.core.AppTheme
import squash.analyzer.core.GameNotes
import squash.analyzer.core.PracticeMatches
import squash.analyzer.core.SquashLevelsLinks
import androidx.compose.foundation.isSystemInDarkTheme
import squash.analyzer.ui.AICoachContext
import squash.analyzer.ui.ResultImageSharing
import squash.analyzer.ui.LoginAutofill
import squash.analyzer.ui.BackupContext
import com.squashanalyzer.android.backup.ActivityBackupFiles
import com.squashanalyzer.android.backup.AutoBackup
import com.squashanalyzer.android.data.BackgroundTeamMatchStore
import com.squashanalyzer.android.data.RoomBackupStore
import com.squashanalyzer.android.data.RoomTestDataStore
import com.squashanalyzer.android.aicoach.HttpAICoachTransport
import com.squashanalyzer.android.live.HttpLiveTransport
import com.squashanalyzer.android.live.FcmLiveFollowPresenter
import com.squashanalyzer.android.live.LiveAlerts
import com.squashanalyzer.android.live.FirebaseConfig
import com.squashanalyzer.android.live.AndroidTeamAlertPlatform
import squash.analyzer.core.TeamAlertFollow
import squash.analyzer.core.TeamMatchSupport
import squash.analyzer.core.LiveFollow
import squash.analyzer.core.LiveFollowError
import squash.analyzer.core.LiveFollowLink
import squash.analyzer.core.LiveFollowTarget
import kotlinx.coroutines.CompletableDeferred
import androidx.activity.result.contract.ActivityResultContracts
import com.squashanalyzer.android.aicoach.KeystoreAPIKeyStore
import com.squashanalyzer.android.league.HttpLeaguePageLoader
import com.squashanalyzer.android.backup.ActivityPlayerFiles
import com.squashanalyzer.android.backup.AndroidAvatarSource
import squash.analyzer.ui.AndroidHomeView
import com.squashanalyzer.android.data.AppDatabase
import com.squashanalyzer.android.data.RoomPlayerStore
import com.squashanalyzer.android.data.MatchStore
import com.squashanalyzer.android.data.RoomCoachMatchStore
import com.squashanalyzer.android.data.RefereeMatchStore
import com.squashanalyzer.android.data.RoomRefereeMatchStore
import com.squashanalyzer.android.data.BadgeAwardStore
import com.squashanalyzer.android.data.RoomMatchHistoryStore

/** Only the Android lifecycle lives here; the screen is shared SwiftUI. */
class SquashApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        ProcessInfo.launch(applicationContext)
        // Live score on the lock screen: pushes arrive also while no screen is open
        FirebaseConfig.initialize(this)
        // Firebase Test Lab taps around at random: it never reaches the live server (docs/toestellentest.md)
        if (!isFirebaseTestLab(this)) LiveFollow.shared.transport = HttpLiveTransport()
        LiveFollow.shared.presenter = FcmLiveFollowPresenter(applicationContext)
        // "Melding bij elke game" (shared settings screen): sent with every registration
        LiveAlerts.start(applicationContext)
        // A live team match this phone takes part in: notifications when a
        // teammate's partij starts or is decided, and at the result (4.0, T6)
        TeamAlertFollow.shared.platform = AndroidTeamAlertPlatform(applicationContext)
    }
}

class MainActivity : AppCompatActivity() {
    /** Card links opened from WhatsApp, the browser, … wait here for the import screen */
    private val cardInbox = CardInbox()
    private lateinit var autoBackup: AutoBackup
    /** For Pionier at every resume (BadgeSeason); set in onCreate */
    private var badges: BadgeAwardStore? = null
    /// Competitie's store, for the live sync when the app comes back
    private var teamMatches: BackgroundTeamMatchStore? = null

    /** Live score on the lock screen: the notification permission, asked when following (Android 13+) */
    private var notificationAnswer: CompletableDeferred<Boolean>? = null
    private val notificationPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        notificationAnswer?.complete(granted)
        notificationAnswer = null
    }
    private val askNotificationPermission: suspend () -> Boolean = {
        if (android.os.Build.VERSION.SDK_INT < 33) {
            false
        } else {
            val answer = CompletableDeferred<Boolean>()
            notificationAnswer?.complete(false)
            notificationAnswer = answer
            notificationPermission.launch(android.Manifest.permission.POST_NOTIFICATIONS)
            answer.await()
        }
    }

    @OptIn(ExperimentalMaterial3Api::class) // material3TopAppBar options (page title size)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        UIApplication.launch(this)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
        )
        val playerStore = RoomPlayerStore(AppDatabase.get(this).playerDao())
        val coachMatchStore = MatchStore(AppDatabase.get(this).matchDao())
        val refereeMatchDataStore = RefereeMatchStore(AppDatabase.get(this).refereeMatchDao())
        val db = AppDatabase.get(this)
        val badgeAwardStore = BadgeAwardStore(db.badgeAwardDao(), db.playerDao(),
            coachMatchStore, refereeMatchDataStore, badgeInstallId(), transaction = { block -> db.withTransaction { block() } })
        badges = badgeAwardStore
        (LiveFollow.shared.presenter as? FcmLiveFollowPresenter)?.requestNotificationPermission = askNotificationPermission
        (TeamAlertFollow.shared.platform as? AndroidTeamAlertPlatform)?.requestNotificationPermission = askNotificationPermission
        // Not again after a rotation: the link was already taken in (or dismissed)
        if (savedInstanceState == null) receiveCardLink(intent)
        val matchStore = RoomCoachMatchStore(coachMatchStore, badgeAwardStore)
        val refereeMatchStore = RoomRefereeMatchStore(refereeMatchDataStore, badgeAwardStore)
        val historyStore = RoomMatchHistoryStore(coachMatchStore, refereeMatchDataStore, matchStore, refereeMatchStore, badgeAwardStore)
        val leagueTeamFetcher = LeagueTeamFetcher(loader = HttpLeaguePageLoader())
        // Competitie: team matches in one JSON file in the app's files directory (Core's file, off the main thread)
        val teamDirectory = URL(fileURLWithPath = filesDir.absolutePath, isDirectory = true)
        val teamMatchStore = BackgroundTeamMatchStore(directory = teamDirectory)
        teamMatches = teamMatchStore
        // Teamspeler and Matchwinnaar follow the team matches (4.0, T7)
        teamMatchStore.onChange = { syncTeamBadges() }
        // 4.0, T6: the live team matches in it are followed with notifications
        TeamAlertFollow.shared.store = teamMatchStore
        // The coach's notes per game live next to the team matches (GameNotes)
        GameNotes.shared.configure(directory = teamDirectory)
        // Oefenpartijen (no badges, not in the profile) in the same folder
        PracticeMatches.shared.configure(directory = teamDirectory)
        SquashLevelsLinks.shared.configure(directory = teamDirectory)
        // Registers activity-result launchers, so it must exist before the activity starts
        val appVersion = "Android " + (packageManager.getPackageInfo(packageName, 0).versionName ?: "?")
        val backupStore = RoomBackupStore(db, teamDirectory)
        autoBackup = AutoBackup(this, backupStore, appVersion)
        val backup = BackupContext(store = backupStore, files = ActivityBackupFiles(this), appVersion = appVersion, auto = autoBackup)
        // "Testgegevens opruimen", once after the badge reset (BadgeSeason)
        val testDataStore = RoomTestDataStore(coachMatchStore, refereeMatchDataStore, badgeAwardStore, teamMatchStore,
            backupStore, appVersion, java.io.File(filesDir, "Voor opruimen"))
        val playerFiles = ActivityPlayerFiles(this)
        // AI Coach is off (Features.shared.aiCoach, 11 November 2026): no screens, no calls
        val aiCoach = if (Features.shared.aiCoach) AICoachContext(keyStore = KeystoreAPIKeyStore(this), client = AICoachClient(transport = HttpAICoachTransport())) else null
        // 4.0 behind a switch (docs/releaseplan-3x-4.0.md): -PsquashPlayerAccount=true
        Features.shared.playerAccount = BuildConfig.PLAYER_ACCOUNT
        // Coach per device (docs/voorstel-coachen-per-toestel.md): what Coach offers
        // follows the memory here and the height the coach screens measure themselves
        fillDeviceProfile()
        // Tools for testers in Instellingen: debug builds, or seven taps on the version
        // line in Over de app (TesterUnlock; Play cannot tell a test build from the store build)
        TesterUnlock.builtIn = BuildConfig.DEBUG
        TesterUnlock.apply()
        if (Features.shared.playerAccount) {
            // The player account: its outgoing matches next to the team matches, the
            // refresh token and device key sealed with the Keystore
            AccountOutbox.shared.configure(directory = teamDirectory)
            PlayerAccount.shared.configure(
                endpoints = AccountEndpoints.from(server = BuildConfig.ACCOUNT_SERVER, apiKey = BuildConfig.FIREBASE_API_KEY, defaultHost = "10.0.2.2"),
                transport = HttpLiveTransport(),
                secrets = KeystoreAccountSecrets(this),
            )
            // The avatar in Mijn account: the system photo picker, scaled like a player photo
            PlayerAccount.shared.avatarSource = AndroidAvatarSource(playerFiles)
            // The matches in your account come to Afgeronde wedstrijden (AccountSync)
            AccountSync.shared.configure(history = historyStore, players = playerStore, photos = playerStore)
            lifecycleScope.launch {
                PlayerAccount.shared.sendOutbox()
                AccountSync.shared.run()
                // Avatars of the players linked to an SBN player (AccountAvatars)
                AccountSync.shared.syncAvatars()
            }
        }
        // Live meekijken: the shared LiveShare sends the state through this (server/live)
        // Not in Firebase Test Lab: its random taps must not end up on the live server or a club screen
        if (!isFirebaseTestLab(this)) LiveShare.shared.transport = HttpLiveTransport()
        // The anonymous daily usage count (AppUsage): only release builds report, never a test run
        AppUsage.shared.version = AppUsage.marketingVersion(from = packageManager.getPackageInfo(packageName, 0).versionName ?: "")
        if (!BuildConfig.DEBUG && !isInstrumentedTest()) AppUsage.shared.transport = HttpLiveTransport()
        // "Deel als plaatje" in Deel score: the result card as a PNG (ResultImage)
        // The PNG is drawn and written off the main thread; the static hook is
        // cleared in onDestroy so it never keeps an old Activity alive
        ResultImageSharing.share = resultImageShare
        // No password manager on name fields; only the sign-in form of Mijn account takes part
        AutofillGate.install(this)
        LoginAutofill.onLoginVisible = loginAutofillVisible
        setContent {
            val stateHolder = rememberSaveableStateHolder()
            stateHolder.SaveableStateProvider(true) {
                // Weergave (Systeem, Licht, Donker): the base scheme of every screen and top
                // bar is the app's choice; only under Systeem does it follow the phone
                val systemDark = isSystemInDarkTheme()
                val theme = AppTheme.shared
                val light = if (theme.followsSystem) !systemDark else theme.isLight
                // Status and navigation bar icons dark on the light theme, light on the dark one
                SideEffect {
                    val bar = if (light) SystemBarStyle.light(android.graphics.Color.TRANSPARENT, android.graphics.Color.TRANSPARENT)
                        else SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
                    enableEdgeToEdge(statusBarStyle = bar, navigationBarStyle = bar)
                }
                PresentationRoot(defaultColorScheme = if (light) ColorScheme.light else ColorScheme.dark, context = ComposeContext()) { context ->
                    Box(modifier = context.modifier.fillMaxSize()) {
                        AndroidHomeView(playerStore = playerStore, badgeStore = badgeAwardStore, historyStore = historyStore, matchStore = matchStore, refereeMatchStore = refereeMatchStore, shareText = { startActivity(shareTextIntent(it)) }, cardInbox = cardInbox, cardImportStore = badgeAwardStore, leagueTeamFetcher = leagueTeamFetcher, aiCoach = aiCoach, backup = backup, photoStore = playerStore, filePicker = playerFiles, shareCard = { snapshot, text -> shareOffMainThread { CardImage.shareIntent(this@MainActivity, snapshot, text) } }, teamMatchStore = teamMatchStore, testDataStore = testDataStore, onLanguage = { code -> applyAppLanguage(code) })
                            // Page titles 20 sp semibold on every top bar, as PageTitleStyle on iOS (docs/style/README.md)
                            .material3TopAppBar { options ->
                                val title = options.title
                                options.copy(title = {
                                    ProvideTextStyle(MaterialTheme.typography.titleLarge.copy(fontSize = 20.sp, fontWeight = FontWeight.SemiBold)) { title() }
                                })
                            }
                            .Compose(context = context.content())
                    }
                }
                SideEffect { stateHolder.removeState(true) }
            }
        }
    }

    /** Automatic backup, at most once a week, when the app goes to the background (after the evening's matches) */
    /** A live final score that could not be sent (no network) goes now */
    override fun onResume() {
        super.onResume()
        lifecycleScope.launch { LiveShare.shared.retryPending() }
        lifecycleScope.launch { TeamLive.shared.retryPending() }
        // What teammates put on the live pages while the app was away
        teamMatches?.let { store ->
            lifecycleScope.launch {
                runCatching { TeamLiveSync.pull(store = store) }
                syncTeamBadges()
            }
        }
        lifecycleScope.launch { AppUsage.shared.appOpened() }
        // A teammate's new team match is looked for (and joined) at once, not within a minute
        TeamMatchSupport.noteChange()
        // Pionier after the badge reset, also for a card from before it imported since
        badges?.let { store -> lifecycleScope.launch { runCatching { store.grantPioneers() } } }
    }

    /** Competition badges (4.0, T7) in line with the team matches on this device */
    private suspend fun syncTeamBadges() {
        val store = teamMatches ?: return
        val awards = badges ?: return
        runCatching { awards.syncTeamAwards(store.loadAll()) }
    }

    private val loginAutofillVisible: (Boolean) -> Unit = { visible -> AutofillGate.setLoginVisible(visible) }
    private val resultImageShare: (ResultCard) -> Unit = { card -> shareOffMainThread { ResultImage.shareIntent(this, card) } }

    /** Renders a share picture on Dispatchers.IO, then opens the share sheet */
    private fun shareOffMainThread(makeIntent: () -> Intent) {
        lifecycleScope.launch {
            val intent = withContext(Dispatchers.IO) { runCatching(makeIntent).getOrNull() } ?: return@launch
            startActivity(intent)
        }
    }

    override fun onDestroy() {
        if (ResultImageSharing.share === resultImageShare) ResultImageSharing.share = null
        if (LoginAutofill.onLoginVisible === loginAutofillVisible) LoginAutofill.onLoginVisible = null
        AutofillGate.uninstall(this)
        val presenter = LiveFollow.shared.presenter as? FcmLiveFollowPresenter
        if (presenter?.requestNotificationPermission === askNotificationPermission) presenter.requestNotificationPermission = null
        val teamAlerts = TeamAlertFollow.shared.platform as? AndroidTeamAlertPlatform
        if (teamAlerts?.requestNotificationPermission === askNotificationPermission) teamAlerts.requestNotificationPermission = null
        super.onDestroy()
    }

    override fun onStop() {
        super.onStop()
        autoBackup.runIfDueInBackground()
    }

    /** `launchMode="singleTask"`: a link opened while the app runs arrives here */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receiveCardLink(intent)
    }

    /** Decoded off the main thread (a link is untrusted input), handed over on it */
    private fun receiveCardLink(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val link = intent.dataString ?: return
        // 4.0: a match someone shared for your account ("Stuur naar speler")
        if (Features.shared.playerAccount) {
            AccountClaimLink.token(from = link)?.let { token ->
                PlayerAccount.shared.pendingClaim = token
                return
            }
        }
        // A live match to follow (https://squashanalyzer.com/volg/#<id>, squashanalyzer://volg#<id>): the home
        // screen opens Wedstrijd volgen with it, which follows the match and shows its scoreboard
        if (LiveFollowLink.isFollowLink(link)) {
            val target = LiveFollowLink.parse(link)
            if (target == null) showNewerAppNeeded() else LiveFollow.shared.pendingLink = target.appLink
            return
        }
        lifecycleScope.launch {
            // An invitation to a live team match is checked first: it is small and no card
            val invite = withContext(Dispatchers.Default) { CardInbox.invite(from = link) }
            if (invite != null) {
                cardInbox.acceptTeam(invite)
                return@launch
            }
            val snapshot = withContext(Dispatchers.Default) { CardInbox.snapshot(from = link) }
            if (snapshot != null) {
                cardInbox.accept(snapshot)
            } else if (CardInbox.needsNewerApp(link)) {
                showNewerAppNeeded()
            }
        }
    }

    /** A link of ours this version cannot open (made by a newer app): say so instead of nothing */
    private fun showNewerAppNeeded() {
        val texts = HostLocale.texts(this)
        AlertDialog.Builder(this, androidx.appcompat.R.style.Theme_AppCompat_Dialog_Alert)
            .setTitle(texts.getString(R.string.newer_app_title))
            .setMessage(texts.getString(R.string.newer_app_update, CardInbox.newerAppText))
            .setPositiveButton(texts.getString(R.string.newer_app_store)) { _, _ ->
                startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(CardInbox.playStoreLink)))
            }
            .setNegativeButton(texts.getString(R.string.newer_app_later), null)
            .show()
    }

    /**
     * Instellingen → Taal: "" follows the phone, "nl" or "en" sets the app's own
     * locale (AppCompat keeps it, also before Android 13), so the Android texts
     * and notifications follow too; the screens redraw in the new language.
     * Core and the shared screens read the same choice (AppLanguage.storageKey).
     */
    fun applyAppLanguage(code: String) {
        androidx.appcompat.app.AppCompatDelegate.setApplicationLocales(
            androidx.core.os.LocaleListCompat.forLanguageTags(code)
        )
    }

    /** Identifies this install as the awarding coach, like iOS' `BadgeAwarder.installId` */
    private fun badgeInstallId(): String {
        // Its own preferences file, left out of the cloud backup and device transfer:
        // a restore onto another phone must not give two phones the same id
        val prefs = getSharedPreferences("squash-analyzer-install", MODE_PRIVATE)
        prefs.getString("badgeInstallId", null)?.let { return it }
        // An id that was kept with the other settings before moves here (and leaves the backed-up file)
        val old = getSharedPreferences("squash-analyzer", MODE_PRIVATE)
        val id = old.getString("badgeInstallId", null) ?: java.util.UUID.randomUUID().toString().uppercase()
        prefs.edit().putString("badgeInstallId", id).apply()
        old.edit().remove("badgeInstallId").apply()
        return id
    }

    private fun isInstrumentedTest(): Boolean = try {
        Class.forName("androidx.test.platform.app.InstrumentationRegistry")
        true
    } catch (e: ClassNotFoundException) {
        false
    }
}

/**
 * The phone's memory for Core's DeviceProfile, once per launch: 3 GB or less (or
 * Android's own low-memory flag) leaves only Eenvoudig coachen. Android 14+ knows
 * the advertised size (3 GB is 3072 MB); older versions report what the kernel
 * leaves, a little under it. An emulator's memory (often 2 GB) says nothing about
 * a phone and is left out, so the tests and the toestellentest keep the full Coach;
 * a debug build takes a level from -PsquashCoachLevel (full, limited or minimal),
 * so the emulator can still show all three.
 */
internal fun MainActivity.fillDeviceProfile() {
    val manager = getSystemService(android.content.Context.ACTIVITY_SERVICE) as android.app.ActivityManager
    val memory = android.app.ActivityManager.MemoryInfo()
    manager.getMemoryInfo(memory)
    val bytes = if (android.os.Build.VERSION.SDK_INT >= 34 && memory.advertisedMem > 0L) memory.advertisedMem else memory.totalMem
    val emulator = android.os.Build.HARDWARE == "ranchu" || android.os.Build.HARDWARE == "goldfish"
    DeviceProfile.shared.levelsOn = true
    DeviceProfile.shared.memoryMB = if (emulator) 0 else (bytes / (1024L * 1024L)).toInt()
    DeviceProfile.shared.lowMemory = !emulator && manager.isLowRamDevice
    if (BuildConfig.DEBUG) DeviceProfile.shared.forcedLevel = DeviceProfile.parseLevel(BuildConfig.COACH_LEVEL)
}

/** Set by Firebase Test Lab on its devices: https://firebase.google.com/docs/test-lab/android/android-studio */
internal fun isFirebaseTestLab(context: android.content.Context): Boolean =
    Settings.System.getString(context.contentResolver, "firebase.test.lab") == "true"
