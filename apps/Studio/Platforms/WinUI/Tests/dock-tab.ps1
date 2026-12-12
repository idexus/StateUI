# SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
# SPDX-License-Identifier: Apache-2.0

# Run against a desktop Studio test window containing README.md and TODO.md.
param([int]$ProcessId)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes,System.Drawing
Add-Type -Namespace StudioTest -Name Mouse -ReferencedAssemblies System.Drawing -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int w, int h, uint flags);
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr window, int index);
[DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr window, uint flag);
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(System.Drawing.Point point);
[DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
[DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra);
'@

$app = if ($ProcessId) { Get-Process -Id $ProcessId } else {
    Get-Process StudioWinUI | Sort-Object StartTime -Descending | Select-Object -First 1
}
$handle = $app.MainWindowHandle
$automation = [System.Windows.Automation.AutomationElement]
$window = $automation::FromHandle($handle)
$walker = [System.Windows.Automation.TreeWalker]::RawViewWalker
function Element([string]$id) {
    $condition = [System.Windows.Automation.PropertyCondition]::new($automation::AutomationIdProperty, $id)
    $found = $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
    if (!$found) { throw "Studio does not show $id." }
    return $found
}
function PanelOf([string]$id) {
    $view = Element $id
    while ($view -and $view.Current.ProcessId -eq $app.Id) {
        if ($view.Current.AutomationId -like 'studio.panel.*') { return $view.Current.AutomationId }
        $view = $walker.GetParent($view)
    }
    throw "No panel contains $id."
}
function MoveMouse([double]$x, [double]$y) {
    $left = [StudioTest.Mouse]::GetSystemMetrics(76)
    $top = [StudioTest.Mouse]::GetSystemMetrics(77)
    $w = [StudioTest.Mouse]::GetSystemMetrics(78)
    $h = [StudioTest.Mouse]::GetSystemMetrics(79)
    [StudioTest.Mouse]::mouse_event(0xC001, [uint32](($x-$left)*65535/($w-1)), [uint32](($y-$top)*65535/($h-1)), 0, [UIntPtr]::Zero)
}
function DockTab {
    (Element 'studio.tab.1').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    $targetPanel = PanelOf 'studio.tab.1'
    $startPanel = PanelOf 'studio.tab.2'
    $split = $startPanel -eq $targetPanel
    $from = (Element 'studio.tab.2').Current.BoundingRectangle
    $to = (Element 'studio.editor.1').Current.BoundingRectangle
    if ($from.IsEmpty -or $to.IsEmpty) { throw 'Both the tab and the destination editor must be visible.' }
    $x = $from.X + $from.Width/2
    $y = $from.Y + $from.Height/2
    $endX = $to.X + $to.Width/2
    $endY = if ($split) { $to.Bottom-16 } else { $to.Y+$to.Height/2 }
    $hit = [StudioTest.Mouse]::WindowFromPoint([Drawing.Point]::new([int]$x,[int]$y))
    if ([StudioTest.Mouse]::GetAncestor($hit,2) -ne $handle) { throw 'Another window covers the source tab.' }
    MoveMouse $x $y
    [StudioTest.Mouse]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
    try {
        Start-Sleep -Milliseconds 120
        foreach ($step in 1..30) {
            MoveMouse ($x+($endX-$x)*$step/30) ($y+($endY-$y)*$step/30)
            Start-Sleep -Milliseconds 30
        }
    } finally { [StudioTest.Mouse]::mouse_event(4,0,0,0,[UIntPtr]::Zero) }
    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    do {
        Start-Sleep -Milliseconds 80
        $arrived = PanelOf 'studio.tab.2'
        if ($arrived -ne $startPanel -and (($arrived -ne $targetPanel) -eq $split) -and
            (PanelOf 'studio.editor.2') -eq $arrived) { return }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "TODO.md did not dock with its editor. Source $startPanel, destination $targetPanel, result $arrived."
}

$wasTopmost = ([StudioTest.Mouse]::GetWindowLong($handle,-20) -band 8) -ne 0
try {
    [void][StudioTest.Mouse]::SetWindowPos($handle,[IntPtr](-1),0,0,0,0,3)
    [void][StudioTest.Mouse]::SetForegroundWindow($handle)
    DockTab
    DockTab
    Write-Output 'Studio moved the tab and its editor at the edge and in the center.'
} finally {
    if (!$wasTopmost) { [void][StudioTest.Mouse]::SetWindowPos($handle,[IntPtr](-2),0,0,0,0,19) }
}
