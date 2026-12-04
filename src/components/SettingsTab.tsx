import { memo, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Crown,
  Layers,
  Loader2,
  MinusCircle,
  Trash2,
} from 'lucide-react';
import { useFirebaseAuth } from '../contexts/FirebaseContext';
import {
  getHandleInitials,
  type UserProfile,
} from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';
import {
  deleteFirebaseAccountAndData,
  updateFirebasePreferredLocale,
} from '../services/firebaseWorkspace';
import { BottomSheet } from './BottomSheet';

interface SettingsTabProps {
  profile: UserProfile;
  onManageAccount: () => void;
  onAccountDeleted: () => void;
}

interface ToggleRowProps {
  title: string;
  subtitle: string;
  checked: boolean;
  onToggle: () => void;
}

const ToggleRow = memo(function ToggleRow({
  title,
  subtitle,
  checked,
  onToggle,
}: ToggleRowProps) {
  return (
    <div className="flex items-center justify-between gap-3 px-4 py-3.5">
      <div className="min-w-0">
        <p className="text-[14.5px] font-semibold text-[#F4F6F9]">{title}</p>
        <p className="mt-0.5 text-[12.5px] text-[#7D899C]">{subtitle}</p>
      </div>

      <button
        type="button"
        dir="ltr"
        role="switch"
        aria-checked={checked}
        aria-label={title}
        onClick={onToggle}
        className={`relative flex h-7 w-12 shrink-0 cursor-pointer items-center rounded-full p-1 transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] ${
          checked ? 'bg-[#E88642]' : 'bg-[#262E3D]'
        }`}
      >
        <span
          className={`h-5 w-5 rounded-full bg-[#F4F6F9] shadow-sm transition-transform duration-150 ease-[cubic-bezier(0.16,1,0.3,1)] ${
            checked ? 'translate-x-5' : 'translate-x-0'
          }`}
        />
      </button>
    </div>
  );
});

export const SettingsTab = memo(function SettingsTab({
  profile,
  onManageAccount,
  onAccountDeleted,
}: SettingsTabProps) {
  const { user: firebaseUser } = useFirebaseAuth();
  const { locale, isRtl, t, setLocale, clearStoredPreferences } = useLocale();
  const [buildAlerts, setBuildAlerts] = useState(true);
  const [autoRefresh, setAutoRefresh] = useState(true);
  const [compactLogs, setCompactLogs] = useState(false);
  const [avatarFailed, setAvatarFailed] = useState(false);
  const [deleteSheetOpen, setDeleteSheetOpen] = useState(false);
  const [isDeletingAccount, setIsDeletingAccount] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);
  const ChevronIcon = isRtl ? ChevronLeft : ChevronRight;

  const isVip = profile.subscriptionTier === 'vip';
  const displayHandle = profile.githubUsername.startsWith('@')
    ? profile.githubUsername
    : `@${profile.githubUsername}`;

  const handleSelectLocale = (nextLocale: 'en' | 'ar') => {
    setLocale(nextLocale);
    if (firebaseUser) {
      void updateFirebasePreferredLocale(firebaseUser.uid, nextLocale).catch(
        (err) => console.error(err)
      );
    }
  };

  const handleOpenDeleteSheet = () => {
    setDeleteError(null);
    setDeleteSheetOpen(true);
  };

  const handleConfirmDeleteAccount = async () => {
    if (!firebaseUser || isDeletingAccount) return;
    setIsDeletingAccount(true);
    setDeleteError(null);
    try {
      await deleteFirebaseAccountAndData(firebaseUser);
      clearStoredPreferences();
      onAccountDeleted();
      setDeleteSheetOpen(false);
    } catch (error) {
      console.error('Account deletion failed:', error);
      const code =
        typeof error === 'object' && error !== null && 'code' in error
          ? String((error as { code?: unknown }).code)
          : '';
      if (
        code === 'auth/popup-closed-by-user' ||
        code === 'auth/cancelled-popup-request' ||
        code === 'auth/requires-recent-login' ||
        code === 'auth/user-mismatch'
      ) {
        setDeleteError(t.reauthCancelledError);
      } else if (code === 'auth/popup-blocked') {
        setDeleteError(t.popupBlockedError);
      } else if (code === 'auth/operation-not-allowed') {
        setDeleteError(t.githubProviderDisabledError);
      } else {
        setDeleteError(t.firebaseSyncError);
      }
    } finally {
      setIsDeletingAccount(false);
    }
  };

  return (
    <div className="flex h-full flex-col overflow-y-auto px-5 pb-24 pt-4">
      <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[18px] font-bold tracking-[-0.02em] text-[#F4F6F9]">
        {t.settingsTitle}
      </h2>

      {/* Account Card */}
      <div className="mt-3 flex items-center justify-between gap-3 rounded-[16px] border border-white/8 bg-[#12161F] p-4">
        <div className="flex min-w-0 items-center gap-3.5">
          <div className="flex h-11 w-11 shrink-0 items-center justify-center overflow-hidden rounded-[12px] border border-white/14 bg-[#181D28] font-['Plus_Jakarta_Sans',sans-serif] text-[14px] font-bold text-[#F4F6F9]">
            {profile.avatarUrl && !avatarFailed ? (
              <img
                src={profile.avatarUrl}
                alt={displayHandle}
                loading="lazy"
                decoding="async"
                referrerPolicy="no-referrer"
                onError={() => setAvatarFailed(true)}
                className="h-full w-full object-cover"
              />
            ) : (
              getHandleInitials(profile.githubUsername)
            )}
          </div>
          <div className="min-w-0">
            <p
              dir="ltr"
              className="truncate font-['Plus_Jakarta_Sans',sans-serif] text-[15.5px] font-semibold text-[#F4F6F9]"
            >
              {displayHandle}
            </p>
            <p className="truncate text-[12.5px] text-[#94A0B2]">
              {t.firebaseAccountConnected}
            </p>
          </div>
        </div>

        <button
          type="button"
          onClick={onManageAccount}
          className="min-h-[44px] shrink-0 cursor-pointer rounded-lg px-2.5 text-[13.5px] font-semibold text-[#E88642] transition-colors duration-150 hover:text-[#F4A268] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
        >
          {t.manageAccount}
        </button>
      </div>

      {/* Subscription Plan Section (Free | VIP) */}
      <h3 className="mt-5 px-0.5 text-[13px] font-semibold text-[#94A0B2]">
        {t.subscriptionSection}
      </h3>

      <div
        className={`mt-2 rounded-[16px] border bg-[#12161F] p-4 ${
          isVip ? 'border-[#E88642]/35' : 'border-white/8'
        }`}
      >
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            {isVip ? (
              <Crown className="h-[18px] w-[18px] text-[#E88642]" aria-hidden="true" />
            ) : (
              <Layers className="h-[18px] w-[18px] text-[#94A0B2]" aria-hidden="true" />
            )}
            <span className="text-[14.5px] font-semibold text-[#F4F6F9]">
              {t.subscriptionTierLabel}
            </span>
          </div>

          <span
            className={`font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14px] font-bold ${
              isVip ? 'text-[#E88642]' : 'text-[#F4F6F9]'
            }`}
          >
            {isVip ? t.tierVip : t.tierFree}
          </span>
        </div>

        <p className="mt-1.5 text-[12.5px] text-[#7D899C]">
          {isVip ? t.tierVipDescription : t.tierFreeDescription}
        </p>
      </div>

      {/* Language Switcher Section */}
      <h3 className="mt-5 px-0.5 text-[13px] font-semibold text-[#94A0B2]">
        {t.languageSection}
      </h3>

      <div className="mt-2 rounded-[16px] border border-white/8 bg-[#12161F] p-4">
        <p className="text-[14.5px] font-semibold text-[#F4F6F9]">
          {t.appLanguageTitle}
        </p>
        <p className="mt-0.5 text-[12.5px] text-[#7D899C]">
          {t.appLanguageSubtitle}
        </p>

        <div
          role="radiogroup"
          aria-label={t.appLanguageTitle}
          className="mt-3 grid grid-cols-2 gap-1 rounded-[12px] border border-white/8 bg-[#0A0D12] p-1"
        >
          <button
            type="button"
            role="radio"
            aria-checked={locale === 'en'}
            onClick={() => handleSelectLocale('en')}
            className={`flex h-[44px] cursor-pointer items-center justify-center rounded-[9px] text-[13.5px] transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] ${
              locale === 'en'
                ? 'border border-white/12 bg-[#181D28] font-semibold text-[#F4F6F9]'
                : 'border border-transparent font-medium text-[#7D899C] hover:text-[#F4F6F9]'
            }`}
          >
            {t.languageEnglish}
          </button>

          <button
            type="button"
            role="radio"
            aria-checked={locale === 'ar'}
            onClick={() => handleSelectLocale('ar')}
            className={`flex h-[44px] cursor-pointer items-center justify-center rounded-[9px] text-[13.5px] transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] ${
              locale === 'ar'
                ? 'border border-white/12 bg-[#181D28] font-semibold text-[#F4F6F9]'
                : 'border border-transparent font-medium text-[#7D899C] hover:text-[#F4F6F9]'
            }`}
          >
            {t.languageArabic}
          </button>
        </div>
      </div>

      {/* Preferences Section */}
      <h3 className="mt-5 px-0.5 text-[13px] font-semibold text-[#94A0B2]">
        {t.workflowPreferences}
      </h3>

      <div className="mt-2 divide-y divide-white/8 rounded-[16px] border border-white/8 bg-[#12161F]">
        <ToggleRow
          title={t.buildNotificationsTitle}
          subtitle={t.buildNotificationsSubtitle}
          checked={buildAlerts}
          onToggle={() => setBuildAlerts((v) => !v)}
        />
        <ToggleRow
          title={t.autoRefreshTitle}
          subtitle={t.autoRefreshSubtitle}
          checked={autoRefresh}
          onToggle={() => setAutoRefresh((v) => !v)}
        />
        <ToggleRow
          title={t.compactLogsTitle}
          subtitle={t.compactLogsSubtitle}
          checked={compactLogs}
          onToggle={() => setCompactLogs((v) => !v)}
        />
      </div>

      {/* Direct Account & Data Deletion Section */}
      <h3 className="mt-5 px-0.5 text-[13px] font-semibold text-[#94A0B2]">
        {t.accountAndDataSection}
      </h3>

      <button
        type="button"
        onClick={handleOpenDeleteSheet}
        className="mt-2 flex w-full cursor-pointer items-center justify-between gap-3 rounded-[16px] border border-[#F87171]/25 bg-[#12161F] p-4 text-start transition-colors duration-150 hover:border-[#F87171]/45 hover:bg-[#F87171]/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#F87171]"
      >
        <div className="flex min-w-0 items-center gap-3">
          <Trash2 className="h-5 w-5 shrink-0 text-[#F87171]" aria-hidden="true" />
          <div className="min-w-0">
            <p className="text-[14.5px] font-semibold text-[#F87171]">
              {t.deleteAccountTitle}
            </p>
            <p className="mt-0.5 text-[12.5px] text-[#7D899C]">
              {t.deleteAccountSubtitle}
            </p>
          </div>
        </div>
        <ChevronIcon className="h-5 w-5 shrink-0 text-[#7D899C]" aria-hidden="true" />
      </button>

      {/* Interactive Account & Data Deletion Confirmation Sheet */}
      <BottomSheet
        isOpen={deleteSheetOpen}
        onClose={() => {
          if (!isDeletingAccount) setDeleteSheetOpen(false);
        }}
        title={t.deleteAccountConfirmTitle}
      >
        <div className="flex items-center gap-2.5">
          <Trash2 className="h-5 w-5 shrink-0 text-[#F87171]" aria-hidden="true" />
          <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[19px] font-bold text-[#F4F6F9]">
            {t.deleteAccountConfirmTitle}
          </h2>
        </div>

        <p className="mt-2.5 text-[14px] leading-[1.55] text-[#94A0B2]">
          {t.deleteAccountConfirmBody}
        </p>

        <ul className="mt-4 space-y-2 rounded-[14px] border border-white/8 bg-[#181D28] p-4">
          <li className="flex items-center gap-2.5 text-[13px] text-[#94A0B2]">
            <MinusCircle className="h-4 w-4 shrink-0 text-[#F87171]" aria-hidden="true" />
            <span>{t.deleteBulletSession}</span>
          </li>
          <li className="flex items-center gap-2.5 text-[13px] text-[#94A0B2]">
            <MinusCircle className="h-4 w-4 shrink-0 text-[#F87171]" aria-hidden="true" />
            <span>{t.deleteBulletPrefs}</span>
          </li>
          <li className="flex items-center gap-2.5 text-[13px] text-[#94A0B2]">
            <MinusCircle className="h-4 w-4 shrink-0 text-[#F87171]" aria-hidden="true" />
            <span>{t.deleteBulletHistory}</span>
          </li>
        </ul>

        {deleteError && (
          <p
            role="alert"
            className="mt-3 rounded-[10px] border border-[#F87171]/30 bg-[#F87171]/10 px-3 py-2 text-[12.5px] font-medium text-[#F87171]"
          >
            {deleteError}
          </p>
        )}

        <div className="mt-5 flex flex-col gap-2.5">
          <button
            type="button"
            disabled={isDeletingAccount}
            onClick={() => {
              void handleConfirmDeleteAccount();
            }}
            className="flex h-[50px] w-full cursor-pointer items-center justify-center gap-2 rounded-[14px] bg-[#DC2626] font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[15px] font-semibold text-[#F4F6F9] transition-all duration-150 hover:bg-[#EF4444] active:scale-[0.985] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#F87171] disabled:cursor-default disabled:opacity-75"
          >
            {isDeletingAccount && (
              <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
            )}
            <span>
              {isDeletingAccount ? t.deletingAccountAction : t.confirmDeleteAccount}
            </span>
          </button>
          <button
            type="button"
            disabled={isDeletingAccount}
            onClick={() => setDeleteSheetOpen(false)}
            className="flex h-[46px] w-full cursor-pointer items-center justify-center rounded-[14px] text-[14px] font-medium text-[#94A0B2] transition-colors duration-150 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] disabled:cursor-default disabled:opacity-50"
          >
            {t.cancel}
          </button>
        </div>
      </BottomSheet>
    </div>
  );
});
