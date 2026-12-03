<#
    XAML of the window of the configuration of the domain (Start-OADUCConfigurationConsole): the
    settings of OADUC for the domain, each with its value, its default and where the value comes
    from; the setting selected, its description and its value: set (a check box, a list or a text,
    the groups chosen in the domain for a list of groups) or back to its default; Save writes the
    configuration of the domain. The header has the theme; the status bar the computer, the domain
    and the domain controller read.
#>

function Get-OADUCConfigurationConsoleXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Configuration of the domain'
        Width='1180' Height='760'
        MinWidth='820' MinHeight='520'
        WindowStartupLocation='CenterScreen'
        Background='{DynamicResource BackgroundBrush}'
        Name='ConfigurationConsoleWindow'>

$(Get-OADUCWindowResourceXaml)

    <Grid RowDefinitions='Auto,*,Auto'>

        <!-- Header: logo, title, the domain and its file, theme -->
        <Border Grid.Row='0' Background='{DynamicResource BackgroundBrush}' BorderThickness='0,0,0,1'
                BorderBrush='{DynamicResource BorderBrush}' Padding='20,16'>
            <Grid ColumnDefinitions='Auto,*,Auto'>
                <Image Grid.Column='0' Name='logoImage' Width='44' Height='44' VerticalAlignment='Center' Margin='0,0,12,0'
                       RenderOptions.BitmapInterpolationMode='HighQuality'/>
                <StackPanel Grid.Column='1' VerticalAlignment='Center' Margin='0,0,16,0'>
                    <TextBlock Text='Configuration of the domain' FontSize='22' FontWeight='Bold' TextTrimming='CharacterEllipsis' Foreground='{DynamicResource TextBrush}'/>
                    <TextBlock Name='subtitleTextBlock' FontSize='12' TextTrimming='CharacterEllipsis'
                               ToolTip.Tip='{Binding Text, RelativeSource={RelativeSource Self}}'
                               Foreground='{DynamicResource SecondaryTextBrush}' Margin='0,2,0,0'/>
                </StackPanel>
                <Button Grid.Column='2' Name='themeToggleButton' Height='36' Width='140' VerticalAlignment='Center'>
                    <StackPanel Orientation='Horizontal' Spacing='8'>
                        <PathIcon Name='themeToggleIcon' Data='{StaticResource Icon.weather-moon}'/>
                        <TextBlock Name='themeToggleText' Text='Dark mode' VerticalAlignment='Center'/>
                    </StackPanel>
                </Button>
            </Grid>
        </Border>

        <Grid Grid.Row='1' RowDefinitions='Auto,Auto,*,Auto'>
            <!-- No domain read: the sample of OADUC is shown -->
            <Border Grid.Row='0' Name='demoBanner' IsVisible='False' Margin='16,16,16,0' Padding='12,8' CornerRadius='6' Background='#FFF4CE'>
                <TextBlock TextWrapping='Wrap' Foreground='#1F1F1F' FontSize='12'
                           Text='No domain was found: the configuration shown is the one of the sample of OADUC, and its changes stay in memory.'/>
            </Border>
            <!-- Why the domain or its configuration could not be read, or why it is not saved -->
            <Border Grid.Row='1' Name='errorBanner' IsVisible='False' Margin='16,16,16,0' Padding='12,8'
                    CornerRadius='6' BorderThickness='1' BorderBrush='#D13438' Background='{DynamicResource SecondaryBackgroundBrush}'>
                <TextBlock Name='errorBannerTextBlock' TextWrapping='Wrap' Foreground='#D13438'/>
            </Border>

            <!-- The settings | the setting selected -->
            <Grid Grid.Row='2' ColumnDefinitions='3*,2*'>
                <Border Grid.Column='0' Background='{DynamicResource BackgroundBrush}' Margin='16,16,8,8' CornerRadius='8'
                        BorderThickness='1' BorderBrush='{DynamicResource BorderBrush}' BoxShadow='0 2 10 0 #1A000000'>
                    <Grid RowDefinitions='Auto,*'>
                        <Border Grid.Row='0' Background='{DynamicResource HeaderBackgroundBrush}' Padding='16,12' CornerRadius='8,8,0,0'>
                            <StackPanel>
                                <StackPanel Orientation='Horizontal' Spacing='8'>
                                    <PathIcon Data='{StaticResource Icon.settings}' Foreground='{DynamicResource HeaderTextBrush}'/>
                                    <TextBlock Text='Settings' FontSize='15' FontWeight='SemiBold' Foreground='{DynamicResource HeaderTextBrush}'/>
                                </StackPanel>
                                <TextBlock Name='pathTextBlock' FontSize='12' Margin='24,2,0,0' TextWrapping='Wrap'
                                           Foreground='{DynamicResource SecondaryTextBrush}'/>
                            </StackPanel>
                        </Border>
                        <ListBox Grid.Row='1' Name='settingsList' Margin='8' Background='Transparent'>
                            <ListBox.ItemTemplate>
                                <DataTemplate>
                                    <Grid ColumnDefinitions='*,Auto' Margin='4,4'>
                                        <StackPanel Spacing='2'>
                                            <TextBlock Text='{Binding Key}' FontWeight='SemiBold' TextTrimming='CharacterEllipsis'/>
                                            <TextBlock Text='{Binding Value}' FontSize='12' TextWrapping='Wrap'/>
                                            <TextBlock Text='{Binding Default}' FontSize='11' TextTrimming='CharacterEllipsis' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                        </StackPanel>
                                        <Border Grid.Column='1' Background='{Binding SourceBrush}' CornerRadius='3' Padding='6,1' VerticalAlignment='Top' Margin='12,0,0,0'>
                                            <TextBlock Text='{Binding Source}' Foreground='White' FontSize='11' FontWeight='SemiBold'/>
                                        </Border>
                                    </Grid>
                                </DataTemplate>
                            </ListBox.ItemTemplate>
                        </ListBox>
                    </Grid>
                </Border>

                <Border Grid.Column='1' Background='{DynamicResource BackgroundBrush}' Margin='8,16,16,8' CornerRadius='8'
                        BorderThickness='1' BorderBrush='{DynamicResource BorderBrush}' BoxShadow='0 2 10 0 #1A000000'>
                    <Grid RowDefinitions='Auto,*'>
                        <Border Grid.Row='0' Background='{DynamicResource HeaderBackgroundBrush}' Padding='16,12' CornerRadius='8,8,0,0'>
                            <StackPanel Orientation='Horizontal' Spacing='8'>
                                <PathIcon Data='{StaticResource Icon.edit}' Foreground='{DynamicResource HeaderTextBrush}'/>
                                <TextBlock Text='The setting' FontSize='15' FontWeight='SemiBold' Foreground='{DynamicResource HeaderTextBrush}'/>
                            </StackPanel>
                        </Border>
                        <ScrollViewer Grid.Row='1'>
                            <Panel Margin='16'>
                                <TextBlock Name='noSettingTextBlock' Text='Choose a setting in the list.' TextWrapping='Wrap'
                                           Foreground='{DynamicResource SecondaryTextBrush}'/>
                                <StackPanel Name='settingPanel' Spacing='10' IsVisible='False'>
                                    <TextBlock Name='settingKeyTextBlock' FontSize='16' FontWeight='SemiBold' TextWrapping='Wrap' Foreground='{DynamicResource TextBrush}'/>
                                    <TextBlock Name='settingDescriptionTextBlock' TextWrapping='Wrap' FontSize='12' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                    <TextBlock Name='settingDefaultTextBlock' TextWrapping='Wrap' FontSize='12' Foreground='{DynamicResource SecondaryTextBrush}'/>
                                    <TextBlock Text='Value' FontWeight='SemiBold' Margin='0,6,0,0' Foreground='{DynamicResource TextBrush}'/>
                                    <CheckBox Name='valueCheckBox' Content='Yes' IsVisible='False'/>
                                    <ComboBox Name='valueComboBox' HorizontalAlignment='Stretch' IsVisible='False'/>
                                    <TextBox Name='valueTextBox' TextWrapping='Wrap' AcceptsReturn='False'/>
                                    <Button Name='groupsButton' IsVisible='False' ToolTip.Tip='Choose groups of the domain and add their names to the list'>
                                        <StackPanel Orientation='Horizontal' Spacing='8'>
                                            <PathIcon Data='{StaticResource Icon.people}'/>
                                            <TextBlock Text='Add groups...' VerticalAlignment='Center'/>
                                        </StackPanel>
                                    </Button>
                                    <StackPanel Orientation='Horizontal' Spacing='8' Margin='0,6,0,0'>
                                        <Button Name='setButton' ToolTip.Tip='Keeps this value for the domain, to be saved'>
                                            <StackPanel Orientation='Horizontal' Spacing='8'>
                                                <PathIcon Data='{StaticResource Icon.edit}'/>
                                                <TextBlock Text='Set the value' VerticalAlignment='Center'/>
                                            </StackPanel>
                                        </Button>
                                        <Button Name='removeButton' ToolTip.Tip='Takes the setting out of the configuration of the domain: its default applies'>
                                            <StackPanel Orientation='Horizontal' Spacing='8'>
                                                <PathIcon Data='{StaticResource Icon.arrow-undo}'/>
                                                <TextBlock Text='Use the default' VerticalAlignment='Center'/>
                                            </StackPanel>
                                        </Button>
                                    </StackPanel>
                                </StackPanel>
                            </Panel>
                        </ScrollViewer>
                    </Grid>
                </Border>
            </Grid>

            <!-- What was done, or why not; Save -->
            <Grid Grid.Row='3' ColumnDefinitions='*,Auto' Margin='20,4,16,12'>
                <TextBlock Grid.Column='0' Name='statusTextBlock' TextWrapping='Wrap' VerticalAlignment='Center' FontSize='12' Margin='0,0,12,0'/>
                <Button Grid.Column='1' Name='saveButton' Height='36' MinWidth='120'>
                    <StackPanel Orientation='Horizontal' Spacing='8'>
                        <PathIcon Data='{StaticResource Icon.save}'/>
                        <TextBlock Text='Save' VerticalAlignment='Center'/>
                    </StackPanel>
                </Button>
            </Grid>
        </Grid>

        <!-- Status bar: this computer, its addresses, the domain, the domain controller read, the account, the version -->
        <Border Grid.Row='2' Name='statusBar' Background='{DynamicResource HeaderBackgroundBrush}'
                BorderThickness='0,1,0,0' BorderBrush='{DynamicResource BorderBrush}' Padding='16,6'>
            <ItemsControl Name='statusBarList'>
                <ItemsControl.ItemsPanel>
                    <ItemsPanelTemplate>
                        <WrapPanel Orientation='Horizontal'/>
                    </ItemsPanelTemplate>
                </ItemsControl.ItemsPanel>
                <ItemsControl.ItemTemplate>
                    <DataTemplate>
                        <StackPanel Orientation='Horizontal' Spacing='6' Margin='0,0,24,0' ToolTip.Tip='{Binding ToolTip}'>
                            <PathIcon Data='{Binding IconData}' Width='14' Height='14' Foreground='{DynamicResource SecondaryTextBrush}'/>
                            <TextBlock Text='{Binding Text}' FontSize='12' VerticalAlignment='Center' Foreground='{DynamicResource TextBrush}'/>
                            <Ellipse Width='9' Height='9' VerticalAlignment='Center' Fill='{Binding BadgeBrush}' IsVisible='{Binding HasBadge}'/>
                        </StackPanel>
                    </DataTemplate>
                </ItemsControl.ItemTemplate>
            </ItemsControl>
        </Border>
    </Grid>
</Window>
"@
}
