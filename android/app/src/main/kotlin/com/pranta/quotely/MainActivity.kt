package com.pranta.quotely

import android.animation.ValueAnimator
import android.app.UiModeManager
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.ActivityInfo
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.widget.FrameLayout
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import java.time.Duration
import java.time.Instant

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // The explicit edge-to-edge opt-in, for EVERY Android version. Android
        // 15 forces it on apps targeting SDK 35+, but on 14 and below the app
        // only gets it if we ask. Play Console checks for exactly this call -
        // setDecorFitsSystemWindows(false) does the same job but is not what
        // the scanner recognises, which is what raised "Edge-to-edge may not
        // display for all users" against release 17.
        //
        // androidx.core variant rather than androidx.activity.enableEdgeToEdge()
        // because the latter is an extension on ComponentActivity, and
        // FlutterActivity inherits from plain Activity. core 1.16+ added this
        // Window-based overload for exactly that case.
        //
        // Unlike snake_classic this does NOT hide the status bar: Quotely is a
        // normal app with AppBars, so both system bars stay visible and the
        // content simply draws beneath them.
        WindowCompat.enableEdgeToEdge(window)

        // Phones stay portrait; tablets (sw600dp+) rotate freely. Set before
        // super.onCreate so the launch theme never draws in a wrong orientation.
        requestedOrientation =
            if (resources.configuration.smallestScreenWidthDp >= 600)
                ActivityInfo.SCREEN_ORIENTATION_FULL_USER
            else
                ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            followAppTheme()
            // The system plays launch_mark_animated until Flutter can draw,
            // then hands its window over for the sunrise.
            splashScreen.setOnExitAnimationListener { splash ->
                val takeOver = {
                    val scene = LaunchScene(this)
                    splash.addView(scene, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
                    // The animated icon is a surface above everything else: let
                    // the scene draw its identical logo first, then drop it.
                    scene.postOnAnimation {
                        scene.postOnAnimation {
                            splash.iconView?.visibility = View.INVISIBLE
                            LaunchScene.play(splash, scene) { splash.remove() }
                        }
                    }
                }
                // A quick start can get here with the book still opening.
                val left = splash.iconAnimationStart?.let { start ->
                    val length = splash.iconAnimationDuration?.toMillis() ?: 0L
                    length - Duration.between(start, Instant.now()).toMillis()
                } ?: 0L
                if (left > 0 && ValueAnimator.areAnimatorsEnabled()) {
                    splash.postDelayed(takeOver, left.coerceAtMost(910))
                } else {
                    takeOver()
                }
            }
        } else if (savedInstanceState == null) {
            addLaunchCover()
        }
    }

    // Android 11 and below: the window background shows the still mark until
    // Flutter draws. This cover takes its exact place and plays the sunrise.
    private var launchCover: LaunchScene? = null

    private fun addLaunchCover() {
        val cover = LaunchScene(this)
        addContentView(cover, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        launchCover = cover
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        val cover = launchCover ?: return
        launchCover = null
        LaunchScene.play(cover, cover) {
            (cover.parent as? ViewGroup)?.removeView(cover)
        }
    }

    // Light or Dark chosen in Appearance also sets this app's night mode, so
    // the next launch opens on the same page the app will show. "System"
    // hands it back to the phone. Android keeps the value between launches.
    private var themeListener: SharedPreferences.OnSharedPreferenceChangeListener? = null

    private fun followAppTheme() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val apply = {
            val mode = when (prefs.getString(THEME_KEY, null)) {
                "light" -> UiModeManager.MODE_NIGHT_NO
                "dark" -> UiModeManager.MODE_NIGHT_YES
                else -> UiModeManager.MODE_NIGHT_AUTO
            }
            getSystemService(UiModeManager::class.java)?.setApplicationNightMode(mode)
        }
        apply()
        themeListener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == THEME_KEY) apply()
        }.also(prefs::registerOnSharedPreferenceChangeListener)
    }

    private companion object {
        /** kAppearanceThemeKey, as the shared_preferences plugin stores it. */
        const val THEME_KEY = "flutter.appearance-theme-mode"
    }
}
