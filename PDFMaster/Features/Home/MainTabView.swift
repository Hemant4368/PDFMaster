import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var shareInbox: ShareInbox
    @State private var selectedTab: Tab = .files
    @State private var showScanner = false

    enum Tab {
        case files
        case tools
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // MARK: - Content
            TabView(selection: $selectedTab) {
                NavigationStack {
                    HomeView(showScanner: $showScanner)
                        .navigationTitle("PDF Master")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItemGroup(placement: .topBarLeading) {
                                NavigationLink(destination: SettingsView()) {
                                    Image(systemName: "gear")
                                }
                            }
                        }
                }
                .tag(Tab.files)
                .toolbar(.hidden, for: .tabBar)

                NavigationStack {
                    ToolsView(showScanner: $showScanner)
                        .navigationTitle("PDF Master")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItemGroup(placement: .topBarLeading) {
                                NavigationLink(destination: SettingsView()) {
                                    Image(systemName: "gear")
                                }
                            }
                        }
                }
                .tag(Tab.tools)
                .toolbar(.hidden, for: .tabBar)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 60)

            // MARK: - Custom Tab Bar
                
                VStack(spacing: 0) {
                    
                    Divider()
                    
                    HStack {
                        
                        // LEFT TAB
                        
                        Button {
                            selectedTab = .files
                        } label: {
                            
                            VStack(spacing: 4) {
                                
                                Image(systemName: "doc.text.fill")
                                    .font(.system(size: 22))
                                
                                Text("My Files")
                                    .font(.caption2)
                            }
                            .foregroundStyle(
                                selectedTab == .files
                                ? AppTheme.primary
                                : .gray
                            )
                            .frame(maxWidth: .infinity)
                        }
                        
                        
                        // SPACE FOR CENTER BUTTON
                        
                        Spacer()
                            .frame(width: 80)
                        
                        
                        // RIGHT TAB
                        
                        Button {
                            selectedTab = .tools
                        } label: {
                            
                            VStack(spacing: 4) {
                                
                                Image(systemName: "square.grid.2x2.fill")
                                    .font(.system(size: 22))
                                
                                Text("Tools")
                                    .font(.caption2)
                            }
                            .foregroundStyle(
                                selectedTab == .tools
                                ? AppTheme.primary
                                : .gray
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                }
                
                
                // MARK: - CENTER FLOATING BUTTON
                
                Button {
                    showScanner = true
                } label: {
                    
                    ZStack {
                        
                        Circle()
                            .fill(AppTheme.redGradient)
                            .frame(width: 74, height: 74)
                        
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .shadow(
                        color: AppTheme.primary.opacity(0.35),
                        radius: 12,
                        y: 8
                    )
                }
                .offset(y: -20)
            }
            .ignoresSafeArea(.keyboard)
            .fullScreenCover(isPresented: $showScanner) {
                ScannerFlowView()
            }
            .sheet(item: $shareInbox.pendingTool) { tool in
                NavigationStack {
                    ToolRouterView(tool: tool)
                        .environmentObject(shareInbox)
                        .navigationTitle(tool.rawValue)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button("Done") {
                                    shareInbox.pendingTool = nil
                                    shareInbox.pendingURL = nil
                                }
                            }
                        }
                }
            }
        // Removed extra brace here
    }
}


#Preview {
    MainTabView()
}
