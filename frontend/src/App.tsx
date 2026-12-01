import React from 'react';
import { AuthProvider, useAuth } from './context/AuthContext';
import { LoginPage } from './pages/Auth/LoginPage';
import { OnboardingPage } from './pages/Onboarding/OnboardingPage';
import { DashboardPage } from './pages/Dashboard/DashboardPage';
import { Loader2 } from 'lucide-react';

const RootAppContent: React.FC = () => {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="min-h-screen bg-[#F7FAF4] flex flex-col items-center justify-center gap-3">
        <img
          src="/logo.png"
          alt="Beej2Bazaar logo"
          className="h-14 w-14 rounded-2xl shadow-sm animate-bounce object-contain"
        />
        <div className="flex items-center gap-2 text-slate-400 text-xs font-black uppercase tracking-wider">
          <Loader2 className="animate-spin text-[#2E7D32]" size={14} />
          <span>Syncing Profile...</span>
        </div>
      </div>
    );
  }

  if (!user) {
    return <LoginPage />;
  }

  if (!user.is_profile_complete) {
    return <OnboardingPage />;
  }

  return <DashboardPage />;
};

function App() {
  return (
    <AuthProvider>
      <RootAppContent />
    </AuthProvider>
  );
}

export default App;
