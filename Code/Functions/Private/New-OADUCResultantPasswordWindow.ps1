<#
    The resultant password settings of a user or a group, as "View resultant password settings" of
    the Active Directory Administrative Center: the panel shared by the view Resultant Password
    Settings of the console of the password settings (Start-OADUCPasswordPolicyWindow) and by the
    window the console of the users and computers opens from the menu of a user or a group: the PSO
    that applies (or the password policy of the domain) and where it comes from, every PSO that
    concerns the account by order of priority, how it reaches it and why it applies or not, the
    settings that apply, the rule of the groups of the domain controllers.
#>

# The controls of the panel, in the XAML of a window: inside a StackPanel of its own.
function Get-OADUCResultantPasswordPanelXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @'
                                <TextBlock Name='resultTitleTextBlock' FontSize='18' FontWeight='SemiBold' TextWrapping='Wrap'/>
                                <SelectableTextBlock Name='resultSubtitleTextBlock' FontSize='12' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}'/>

                                <!-- What applies -->
                                <Border Margin='0,12,0,4' Padding='14,10' CornerRadius='6' BorderThickness='1' BorderBrush='{DynamicResource PrimaryBrush}'
                                        Background='{DynamicResource SecondaryBackgroundBrush}'>
                                    <StackPanel Spacing='2'>
                                        <TextBlock Name='appliedCaptionTextBlock' Text='Resultant password settings' FontSize='12' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                        <StackPanel Orientation='Horizontal' Spacing='8'>
                                            <PathIcon Data='{StaticResource Icon.key}' Foreground='{DynamicResource PrimaryBrush}'/>
                                            <TextBlock Name='appliedNameTextBlock' FontSize='16' FontWeight='SemiBold' TextWrapping='Wrap'/>
                                        </StackPanel>
                                        <TextBlock Name='appliedSourceTextBlock' FontSize='12' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                        <TextBlock Name='differsTextBlock' FontSize='12' TextWrapping='Wrap' Foreground='#CA5010' IsVisible='False'/>
                                    </StackPanel>
                                </Border>
                                <!-- Every PSO that concerns it, by order of priority -->
                                <TextBlock Text='Password settings by order of priority' FontSize='12' FontWeight='SemiBold' Margin='0,16,0,4'
                                           Foreground='{DynamicResource SecondaryTextBrush}'/>
                                <ItemsControl Name='candidatesList'>
                                    <ItemsControl.ItemTemplate>
                                        <DataTemplate>
                                            <Border BorderThickness='0,0,0,1' BorderBrush='{DynamicResource BorderBrush}' Padding='0,8'>
                                                <Grid ColumnDefinitions='32,*,Auto'>
                                                    <TextBlock Grid.Column='0' Text='{Binding Order}' FontWeight='SemiBold' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                                    <StackPanel Grid.Column='1' Spacing='2'>
                                                        <StackPanel Orientation='Horizontal' Spacing='10'>
                                                            <TextBlock Text='{Binding Name}' FontWeight='SemiBold' TextWrapping='Wrap'/>
                                                            <TextBlock Text='{Binding Precedence}' FontSize='12' VerticalAlignment='Center' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                                        </StackPanel>
                                                        <TextBlock Text='{Binding Through}' FontSize='12' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                                        <TextBlock Text='{Binding Reason}' FontSize='12' TextWrapping='Wrap'/>
                                                    </StackPanel>
                                                    <Border Grid.Column='2' Background='{Binding StatusBrush}' CornerRadius='3' Padding='8,2' VerticalAlignment='Top' Margin='12,0,0,0'>
                                                        <TextBlock Text='{Binding Status}' Foreground='White' FontSize='11' FontWeight='SemiBold'/>
                                                    </Border>
                                                </Grid>
                                            </Border>
                                        </DataTemplate>
                                    </ItemsControl.ItemTemplate>
                                </ItemsControl>
                                <!-- The settings that apply -->
                                <TextBlock Text='Settings that apply' FontSize='12' FontWeight='SemiBold' Margin='0,16,0,4'
                                           Foreground='{DynamicResource SecondaryTextBrush}'/>
                                <ItemsControl Name='resultSettingsList'>
                                    <ItemsControl.ItemTemplate>
                                        <DataTemplate>
                                            <Grid ColumnDefinitions='220,*' Margin='0,2'>
                                                <TextBlock Grid.Column='0' Text='{Binding Key}' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}' Margin='0,0,12,0'/>
                                                <SelectableTextBlock Grid.Column='1' Text='{Binding Value}' TextWrapping='Wrap'/>
                                            </Grid>
                                        </DataTemplate>
                                    </ItemsControl.ItemTemplate>
                                </ItemsControl>

                                <TextBlock Name='groupRuleTextBlock' FontSize='11' TextWrapping='Wrap' Margin='0,8,0,0' Foreground='{DynamicResource SecondaryTextBrush}'/>
'@
}

# What applies to $Account in the controls of the panel ($Controls: the named controls of its
# window); returns the result of Resolve-OADUCPasswordPolicy. An error when it cannot be read.
function Update-OADUCResultantPasswordPanel {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [hashtable]$Controls,
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store,
        [Parameter(Mandatory)] [OADUCPasswordAccount]$Account
    )

    $result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Account
    $Controls.resultTitleTextBlock.Text = '{0} ({1})' -f $Account.Name, (Get-OADUCPasswordAccountKindText -Account $Account)
    $Controls.resultSubtitleTextBlock.Text = $Account.DistinguishedName
    $Controls.appliedCaptionTextBlock.Text = Get-OADUCText $(if ($Account.Kind -eq 'Group') { 'Password settings its members get through this group' } else { 'Resultant password settings' })
    $Controls.appliedNameTextBlock.Text = if ($result.Settings -and $result.Settings.IsDefault) { Get-OADUCText 'Default domain password policy' } else { $result.AppliedPolicy }
    $Controls.appliedSourceTextBlock.Text = if ($result.Source -eq 'DomainController') {
        Get-OADUCText 'Given by the domain controller {0} (msDS-ResultantPSO).' $Store.Server
    } elseif ($Account.Kind -eq 'Group') {
        Get-OADUCText 'For the members of the group that no closer password settings object concerns: one applied to them directly, or with a lower precedence through another group.'
    } else {
        Get-OADUCText 'Computed from the password settings objects and the groups of the account.'
    }
    $Controls.differsTextBlock.IsVisible = [bool]$result.Differs
    $Controls.differsTextBlock.Text = Get-OADUCText 'The domain controller applies {0}; the order of priority of the password settings objects this account reads gives {1}. The domain controller has the last word: the account may not read every password settings object.' $result.AppliedPolicy $result.ComputedPolicy
    $Controls.resultSettingsList.ItemsSource = if ($result.Settings) { @(Get-OADUCPasswordPolicySettingRow -Policy $result.Settings) } else {
        $row = [AvaloniaSettingRow]::new(); $row.Key = Get-OADUCText 'Settings'; $row.Value = Get-OADUCText 'This account cannot read this password settings object.'; @($row)
    }
    $Controls.candidatesList.ItemsSource = @(foreach ($candidate in $result.Candidates) { ConvertTo-OADUCPasswordCandidateRow -Candidate $candidate -Result $result -Store $Store })
    $Controls.groupRuleTextBlock.Text = if ($Store.GroupRule -eq 'Security') {
        Get-OADUCText 'Samba AD: a password settings object applied to a group reaches its members through every security group but the built-in ones (Windows: global security groups only). One applied directly to a user wins over those of its groups; of several, the lowest precedence wins, then the smallest GUID.'
    } else {
        Get-OADUCText 'A password settings object applied to a group reaches its members through global security groups only. One applied directly to a user wins over those of its groups; of several, the lowest precedence wins, then the smallest GUID.'
    }
    $result
}

function Get-OADUCResultantPasswordWindowXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Resultant Password Settings'
        Width='760' Height='680' MinWidth='520' MinHeight='420'
        WindowStartupLocation='CenterOwner'
        Background='{DynamicResource BackgroundBrush}'
        Name='ResultantPasswordWindow'>

$(Get-OADUCWindowResourceXaml)

    <Grid RowDefinitions='*,Auto' Margin='20'>
        <ScrollViewer Grid.Row='0'>
            <StackPanel Spacing='4' Margin='0,0,16,0'>
$(Get-OADUCResultantPasswordPanelXaml)
            </StackPanel>
        </ScrollViewer>
        <Button Grid.Row='1' Name='resultantCloseButton' Content='Close' HorizontalAlignment='Right' MinWidth='96'
                HorizontalContentAlignment='Center' Margin='0,12,0,0' IsCancel='True'/>
    </Grid>
</Window>
"@
}

# The window of the resultant password settings of $Account, not shown: the console of the users
# and computers shows it owned by its window. An error when they cannot be read.
function New-OADUCResultantPasswordWindow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store,
        [Parameter(Mandatory)] [OADUCPasswordAccount]$Account
    )

    $xaml = Get-OADUCResultantPasswordWindowXaml
    $resultant = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $resultant
    Register-OADUCThemeWindow -Window $resultant
    $ui = Get-OADUCAvaloniaNamedControl -Root $resultant -Xaml $xaml
    $resultant.Title = Get-OADUCText 'Resultant Password Settings: {0}' $Account.Name
    $result = Update-OADUCResultantPasswordPanel -Controls $ui -Store $Store -Account $Account
    $resultant.Tag = @{ Window = $resultant; Ui = $ui; Store = $Store; Account = $Account; Result = $result }
    $ui.resultantCloseButton.Add_Click({ param($control) [Avalonia.Controls.TopLevel]::GetTopLevel($control).Close() })
    $resultant
}
