/// Central feature flag registry for gradual feature rollout.
///
/// Future features can be toggled here without touching UI code.
/// When a feature is complete, set the flag to true and publish.
class FeatureFlags {
  // ─── Attendance Methods ───────────────────────────────────────
  static bool faceRecognition = true;
  static bool qrAttendance = false;     // Future
  static bool rfidAttendance = false;   // Future
  static bool fingerprint = false;      // Future
  static bool nfc = false;              // Future

  // ─── Integrations ─────────────────────────────────────────────
  static bool erpIntegration = false;   // Future
  static bool lmsIntegration = false;   // Future
  static bool googleClassroom = false;  // Future
  static bool msTeams = false;          // Future
  static bool zoomAttendance = false;   // Future

  // ─── AI Analytics ─────────────────────────────────────────────
  static bool performancePrediction = false;
  static bool attendancePrediction = false;
  static bool dropoutPrediction = false;

  // ─── Portal ───────────────────────────────────────────────────
  static bool parentPortal = false;     // Future
  static bool guardianNotifications = false;

  // ─── Multi-Tenant ─────────────────────────────────────────────
  static bool multiCampus = false;
  static bool multiUniversity = false;

  // ─── UI ───────────────────────────────────────────────────────
  static bool darkMode = true;
  static bool localization = true;      // English + Urdu

  // ─── DevOps ───────────────────────────────────────────────────
  static bool cloudDeployment = false;
  static bool autoBackup = false;
}
