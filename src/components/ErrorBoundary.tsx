import { Component, type ErrorInfo, type ReactNode } from 'react';
import { AlertTriangle, RotateCcw } from 'lucide-react';

interface ErrorBoundaryProps {
  children: ReactNode;
}

interface ErrorBoundaryState {
  hasError: boolean;
  errorMessage: string;
}

export class ErrorBoundary extends Component<
  ErrorBoundaryProps,
  ErrorBoundaryState
> {
  public state: ErrorBoundaryState = {
    hasError: false,
    errorMessage: '',
  };

  public static getDerivedStateFromError(error: Error): ErrorBoundaryState {
    return {
      hasError: true,
      errorMessage: error.message || 'Unexpected application error.',
    };
  }

  public componentDidCatch(error: Error, errorInfo: ErrorInfo): void {
    console.error('ErrorBoundary caught error:', error, errorInfo);
  }

  private handleReset = (): void => {
    this.setState({ hasError: false, errorMessage: '' });
  };

  public render(): ReactNode {
    if (this.state.hasError) {
      let displayDetail = this.state.errorMessage;
      try {
        const parsed = JSON.parse(this.state.errorMessage) as {
          error?: string;
          operationType?: string;
          path?: string | null;
        };
        if (parsed && parsed.error) {
          displayDetail = `${parsed.operationType ?? 'operation'} on ${parsed.path ?? 'firestore'}: ${parsed.error}`;
        }
      } catch {
        // Plain error message
      }

      return (
        <div className="flex h-[100dvh] w-full items-center justify-center bg-[#06080B] p-6 text-[#F4F6F9]">
          <div className="w-full max-w-[360px] rounded-[20px] border border-white/12 bg-[#12161F] p-6 text-center shadow-2xl">
            <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl border border-[#F87171]/30 bg-[#181D28]">
              <AlertTriangle className="h-6 w-6 text-[#F87171]" aria-hidden="true" />
            </div>
            <h1 className="mt-4 font-['Plus_Jakarta_Sans',sans-serif] text-[18px] font-bold text-[#F4F6F9]">
              Workspace Interrupted
            </h1>
            <p className="mt-2 break-words text-[13px] leading-[1.55] text-[#94A0B2]">
              {displayDetail}
            </p>
            <button
              type="button"
              onClick={this.handleReset}
              className="mt-5 inline-flex h-[44px] w-full cursor-pointer items-center justify-center gap-2 rounded-[12px] bg-[#F4F6F9] text-[14px] font-semibold text-[#0A0D12] transition-colors hover:bg-white"
            >
              <RotateCcw className="h-4 w-4" aria-hidden="true" />
              <span>Reload Workspace</span>
            </button>
          </div>
        </div>
      );
    }

    return this.props.children;
  }
}
