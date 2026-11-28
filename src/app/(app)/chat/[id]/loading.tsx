import PageLoading from "@/app/(app)/loading";
import { ChatSkeleton } from "@/components/chat/v2/pane/chat-skeleton";

/**
 * While a conversation's page is on its way. A computer, and a company without «تيليجرام على التلفون», see the app's usual loading page; a phone with it
 * sees the conversation's own shape in grey (tg-phone.css chooses between the two, so nothing here has to ask who is looking).
 */
export default function ConversationLoading() {
  return (
    <>
      <div data-chat-loading-page="" className="contents">
        <PageLoading />
      </div>
      <div data-chat-loading-chat="" className="hidden h-full flex-col">
        <ChatSkeleton frame className="h-full" />
      </div>
    </>
  );
}
