class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://ppuenornykkqgdxufrkg.supabase.co');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue:
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBwdWVub3JueWtrcWdkeHVmcmtnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTIyNDcyMjYsImV4cCI6MjEwNzgyMzIyNn0.Ot28OVCGsJjSMeJRnEVYt_OINXXusdpq2XFnN23wRBg');
}
