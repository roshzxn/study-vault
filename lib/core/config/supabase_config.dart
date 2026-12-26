class SupabaseConfig {
  // Override via --dart-define-from-file=.env for forks and separate environments.
  // The fallback URL and anon key below are public client-side defaults intended to
  // be protected by Supabase Row Level Security (RLS) policies, not secrets.
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://qzakyjprqtphofrutoxp.supabase.co',
  );
  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InF6YWt5anBycXRwaG9mcnV0b3hwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTMxOTc4NDgsImV4cCI6MjEwODc3Mzg0OH0.khtHtByTmUywkgA2FgAR7pXT_gU5mr9egtwYE8H4HMk',
  );

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
