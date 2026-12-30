//
//  ChatView.swift
//  Dayflow
//
//  Chat interface for asking questions about activity data.
//

import AppKit
import Charts
import SwiftUI

let chatViewDebugTimestampFormatter: DateFormatter = {
  let formatter = DateFormatter()
  formatter.dateFormat = "HH:mm:ss.SSS"
  return formatter
}()

let chatViewMemoryUpdatedFormatter: DateFormatter = {
  let formatter = DateFormatter()
  formatter.setLocalizedDateFormatFromTemplate("MMMd jmm")
  return formatter
}()

struct ChatView: View {
  @Environment(\.dayflowTheme) var theme

  @ObservedObject var chatService = ChatService.shared
  @StateObject var scrollModel = ChatScrollModel()
  @State var inputText = ""
  @State var showWorkDetails = false
  @State var isInputFocused = false
  @State var composerFocusToken = 0
  @Namespace var bottomID
  @AppStorage("dashboardChatProvider") var selectedProviderRaw: String = "gemini"
  @AppStorage("hasChatBetaAccepted") var hasBetaAccepted: Bool = false
  @State var geminiConfigured = false
  @State var codexDetected = false
  @State var claudeDetected = false
  @State var completedAccessBatchCount = 0
  @State var cliDetectionTask: Task<Void, Never>?
  @State var didCheckCLI = false
  @State var showToolSwitchConfirm = false
  @State var pendingProviderSelection: DashboardChatProvider?
  @State var conversationId: UUID?
  @State var didAnimateWelcome = false
  @State var showMemoryPanel = false
  @State var showHistoryPanel = false
  @State var memoryDraft = ""
  @State var storedMemoryBlob = ""
  @State var memoryUpdatedAt: Date?
  @Environment(\.accessibilityReduceMotion) var reduceMotion

  var body: some View {
    ZStack {
      if isUnlocked {
        HStack(spacing: 0) {
          chatContent
          if showHistoryPanel {
            ChatHistoryPanel(
              conversations: chatService.conversations,
              currentConversationID: chatService.currentConversationID,
              isProcessing: chatService.isProcessing,
              onSelect: { openConversation($0) },
              onDelete: { chatService.deleteConversation(id: $0.id) },
              onNewChat: { resetConversation() }
            )
          }
          if showMemoryPanel {
            memoryPanel
          }
          if chatService.showDebugPanel {
            debugPanel
          }
        }
        .transition(.opacity)
      } else {
        betaLockScreen
          .transition(.opacity.combined(with: .move(edge: .bottom)))
      }
    }
    .task {
      guard !didCheckCLI else { return }
      didCheckCLI = true
      refreshChatAccessProgress()
      await refreshRuntimeAvailability()
    }
    .onAppear {
      refreshChatAccessProgress()
      loadMemoryFromStore(resetDraft: true)
      chatService.refreshConversationList()
      Task { await refreshRuntimeAvailability() }
    }
    .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
      refreshChatAccessProgress()
    }
    .onDisappear {
      cliDetectionTask?.cancel()
      cliDetectionTask = nil
    }
    .onChange(of: chatService.messages.count) { _, _ in
      syncMemoryFromStoreIfNeeded()
    }
    .alert("Switch provider?", isPresented: $showToolSwitchConfirm) {
      Button("Switch and Reset", role: .destructive) {
        confirmProviderSwitch()
      }
      Button("Cancel", role: .cancel) {
        pendingProviderSelection = nil
      }
    } message: {
      Text("Switching to \(pendingProviderLabel) will clear this chat's context.")
    }
  }
}
