import { Nav } from './components/Nav';
import { ToastHost } from './components/Toast';
import { TxnSheet } from './components/TxnSheet';
import { HomePage } from './pages/Home';
import { ReviewPage } from './pages/Review';
import { SettingsPage } from './pages/Settings';
import { SpendingPage } from './pages/Spending';
import { TransactionsPage } from './pages/Transactions';
import { useStore } from './lib/store';

const PAGES: Record<string, () => React.JSX.Element> = {
  '/': HomePage,
  '/spending': SpendingPage,
  '/transactions': TransactionsPage,
  '/review': ReviewPage,
  '/settings': SettingsPage,
};

export function App() {
  const { path } = useStore();
  const Page = PAGES[path] ?? PAGES['/']!;
  return (
    <>
      <Nav />
      <div className="md:pl-58">
        <main
          key={path}
          className="mx-auto max-w-276 animate-page-in px-4 pt-[max(1rem,env(safe-area-inset-top))] pb-[calc(6.5rem+env(safe-area-inset-bottom))] md:px-8 md:pt-8 md:pb-12"
        >
          <Page />
        </main>
      </div>
      <TxnSheet />
      <ToastHost />
    </>
  );
}
