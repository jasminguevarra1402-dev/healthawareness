import 'package:flutter/material.dart';

/// Centralised color palette — minimal, pastel, student-friendly design.
///
/// Design spec palette:
///   Primary Dark  #24252A  — headings, buttons, active states
///   Soft Purple   #D7CFFE  — card accent / pill backgrounds
///   Vanilla Cream #FDECBA  — warm card accent
///   Soft Teal     #D3E7E8  — cool card accent
///   White         #FFFFFF  — card surfaces
class AppColors {
  AppColors._();

  // ── Design spec (5 core colors) ───────────────────────────────────────────
  static const Color darkPrimary  = Color(0xFF24252A); // Primary dark
  static const Color softPurple   = Color(0xFFD7CFFE); // Soft purple
  static const Color vanillaCream = Color(0xFFFDECBA); // Vanilla cream
  static const Color softTeal     = Color(0xFFD3E7E8); // Soft teal
  static const Color white        = Color(0xFFFFFFFF); // White

  // ── Semantic primary ──────────────────────────────────────────────────────
  static const Color primary      = darkPrimary;        // Charcoal — buttons, active nav
  static const Color primaryDark  = Color(0xFF1A1B1F);  // Pressed / hover state
  static const Color primaryLight = softPurple;         // Pill / chip bg (#D7CFFE)

  // ── Accent (secondary actions) ────────────────────────────────────────────
  static const Color accent      = Color(0xFF3EACB5);  // Derived teal action
  static const Color accentLight = softTeal;           // Teal card bg (#D3E7E8)

  // ── Warning / Energy ────────────────────────────────────────────────────────────
  static const Color warning      = Color(0xFFF59E0B);
  static const Color warningLight = vanillaCream;       // Warm cream card bg (#FDECBA)

  // ── Danger ───────────────────────────────────────────────────────────────
  static const Color danger      = Color(0xFFE5534B);
  static const Color dangerLight = Color(0xFFFEE2E2);

  // ── Surfaces & backgrounds ───────────────────────────────────────────────
  static const Color background     = Color(0xFFF6F7FB); // Light neutral bg
  static const Color surface        = white;
  static const Color surfaceVariant = Color(0xFFF0F0F6); // Slightly dimmed surface

  // ── Text ─────────────────────────────────────────────────────────────────
  static const Color textPrimary   = darkPrimary; // #24252A
  static const Color textSecondary = Color(0xFF6E6E80);

  // ── Status helpers ───────────────────────────────────────────────────────
  static const Color healthy     = accent;
  static const Color healthyBg   = softTeal;
  static const Color unhealthy   = danger;
  static const Color unhealthyBg = dangerLight;

  // ── UI chrome ────────────────────────────────────────────────────────────
  static const Color border     = Color(0xFFEAEAF0);
  static const Color muted      = Color(0xFFA8A8B8);
  static const Color cardShadow = Color(0x0D24252A); // 5% dark overlay

  // ── Legacy aliases ────────────────────────────────────────────────────────
  static const Color brown     = darkPrimary;
  static const Color brownDark = primaryDark;
  static const Color cream     = softPurple;
}
