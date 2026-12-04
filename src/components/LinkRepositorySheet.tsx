import { useEffect, useRef, useState } from 'react';
import { AppWindow, Upload } from 'lucide-react';
import {
  isValidGitHubRepoUrl,
  type TechStack,
} from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';
import { BottomSheet } from './BottomSheet';

export interface LinkRepositoryFormValues {
  name: string;
  repoUrl: string;
  branch: string;
  stack: TechStack;
  iconFile: File | null;
}

interface LinkRepositorySheetProps {
  isOpen: boolean;
  initialStack: TechStack;
  isSubmitting: boolean;
  onClose: () => void;
  onSubmit: (values: LinkRepositoryFormValues) => Promise<void>;
}

export function LinkRepositorySheet({
  isOpen,
  initialStack,
  isSubmitting,
  onClose,
  onSubmit,
}: LinkRepositorySheetProps) {
  const { t } = useLocale();
  const [name, setName] = useState('');
  const [repoUrl, setRepoUrl] = useState('');
  const [branch, setBranch] = useState('main');
  const [stack, setStack] = useState<TechStack>(initialStack);
  const [iconFile, setIconFile] = useState<File | null>(null);
  const [iconPreviewUrl, setIconPreviewUrl] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    if (isOpen) {
      setStack(initialStack);
      setErrorMsg(null);
    }
  }, [isOpen, initialStack]);

  useEffect(() => {
    return () => {
      if (iconPreviewUrl) {
        URL.revokeObjectURL(iconPreviewUrl);
      }
    };
  }, [iconPreviewUrl]);

  const handleSelectIcon = (file: File | undefined) => {
    if (!file) return;
    const validType = ['image/png', 'image/jpeg', 'image/webp'].includes(
      file.type
    );
    if (!validType || file.size > 2 * 1024 * 1024) {
      setErrorMsg(t.invalidIconError);
      return;
    }

    if (iconPreviewUrl) {
      URL.revokeObjectURL(iconPreviewUrl);
    }
    setErrorMsg(null);
    setIconFile(file);
    setIconPreviewUrl(URL.createObjectURL(file));
  };

  const handleFormSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmedName = name.trim();
    const trimmedUrl = repoUrl.trim();
    if (!trimmedName) {
      setErrorMsg(t.invalidRepoNameError);
      return;
    }
    if (!isValidGitHubRepoUrl(trimmedUrl)) {
      setErrorMsg(t.invalidGithubUrlError);
      return;
    }

    setErrorMsg(null);
    try {
      await onSubmit({
        name: trimmedName,
        repoUrl: trimmedUrl,
        branch: branch.trim() || 'main',
        stack,
        iconFile,
      });
      setName('');
      setRepoUrl('');
      setBranch('main');
      setIconFile(null);
      setIconPreviewUrl(null);
    } catch {
      setErrorMsg(t.firebaseSyncError);
    }
  };

  return (
    <BottomSheet
      isOpen={isOpen}
      onClose={onClose}
      title={t.linkRepositoryTitle}
    >
      <form onSubmit={(e) => void handleFormSubmit(e)} className="space-y-3.5">
        <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[19px] font-bold text-[#F4F6F9]">
          {t.linkRepositoryTitle}
        </h2>

        <div>
          <label className="mb-1.5 block text-[12.5px] font-semibold text-[#94A0B2]">
            {t.repositoryNameLabel}
          </label>
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder={t.repositoryNameHint}
            className="h-[44px] w-full rounded-[12px] border border-white/10 bg-[#181D28] px-3.5 text-[14px] text-[#F4F6F9] placeholder-[#7D899C] focus:border-[#E88642] focus:outline-none"
          />
        </div>

        <div>
          <label className="mb-1.5 block text-[12.5px] font-semibold text-[#94A0B2]">
            {t.repositoryUrlLabel}
          </label>
          <input
            type="url"
            dir="ltr"
            value={repoUrl}
            onChange={(e) => setRepoUrl(e.target.value)}
            placeholder={t.repositoryUrlHint}
            className="h-[44px] w-full rounded-[12px] border border-white/10 bg-[#181D28] px-3.5 text-[14px] text-[#F4F6F9] placeholder-[#7D899C] focus:border-[#E88642] focus:outline-none"
          />
        </div>

        <div>
          <label className="mb-1.5 block text-[12.5px] font-semibold text-[#94A0B2]">
            {t.defaultBranchLabel}
          </label>
          <input
            type="text"
            dir="ltr"
            value={branch}
            onChange={(e) => setBranch(e.target.value)}
            placeholder="main"
            className="h-[44px] w-full rounded-[12px] border border-white/10 bg-[#181D28] px-3.5 text-[14px] text-[#F4F6F9] placeholder-[#7D899C] focus:border-[#E88642] focus:outline-none"
          />
        </div>

        <div>
          <span className="mb-1.5 block text-[12.5px] font-semibold text-[#94A0B2]">
            {t.techStackLabel}
          </span>
          <div className="grid grid-cols-2 gap-2">
            {(['flutter', 'kotlin'] as const).map((option) => (
              <button
                key={option}
                type="button"
                onClick={() => setStack(option)}
                className={`h-[44px] cursor-pointer rounded-[12px] border text-[13.5px] transition-colors duration-150 ${
                  stack === option
                    ? 'border-[#E88642] bg-[#181D28] font-semibold text-[#F4F6F9]'
                    : 'border-white/10 bg-[#0A0D12] font-medium text-[#7D899C] hover:text-[#F4F6F9]'
                }`}
              >
                {option === 'flutter' ? t.flutterStack : t.kotlinStack}
              </button>
            ))}
          </div>
        </div>

        <div>
          <span className="mb-1.5 block text-[12.5px] font-semibold text-[#94A0B2]">
            {t.appIconLabel}
          </span>
          <input
            ref={fileInputRef}
            type="file"
            accept="image/png,image/jpeg,image/webp"
            className="hidden"
            onChange={(e) => {
              const file = e.target.files?.[0];
              e.target.value = '';
              handleSelectIcon(file);
            }}
          />
          <div className="flex items-center gap-3">
            <div className="flex h-12 w-12 shrink-0 items-center justify-center overflow-hidden rounded-[12px] border border-white/14 bg-[#181D28]">
              {iconPreviewUrl ? (
                <img
                  src={iconPreviewUrl}
                  alt="App Icon Preview"
                  className="h-full w-full object-cover"
                />
              ) : (
                <AppWindow className="h-5 w-5 text-[#7D899C]" aria-hidden="true" />
              )}
            </div>
            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              className="flex h-12 flex-1 cursor-pointer items-center justify-center gap-2 rounded-[12px] border border-white/14 text-[13.5px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-white/5"
            >
              <Upload className="h-4 w-4 text-[#E88642]" aria-hidden="true" />
              <span>
                {iconPreviewUrl ? t.changeIconAction : t.uploadIconAction}
              </span>
            </button>
          </div>
        </div>

        {errorMsg && (
          <p role="alert" className="text-[12.5px] text-[#F87171]">
            {errorMsg}
          </p>
        )}

        <div className="flex flex-col gap-2 pt-2">
          <button
            type="submit"
            disabled={isSubmitting}
            className="flex h-[50px] w-full cursor-pointer items-center justify-center rounded-[14px] bg-[#F4F6F9] font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[15px] font-semibold text-[#0A0D12] transition-all duration-150 hover:bg-white active:scale-[0.985] disabled:opacity-60"
          >
            {t.saveRepositoryAction}
          </button>
          <button
            type="button"
            onClick={onClose}
            className="flex h-[46px] w-full cursor-pointer items-center justify-center rounded-[14px] text-[14px] font-medium text-[#94A0B2] transition-colors duration-150 hover:text-[#F4F6F9]"
          >
            {t.cancel}
          </button>
        </div>
      </form>
    </BottomSheet>
  );
}
