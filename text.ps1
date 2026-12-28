# All words on the screen. {0}, {1} are filled in.
$Text = @{
    nl = @{
        title = 'Tool-updater'; progress = '{0} van {1} mappen bekeken'; looking = 'Mappen zoeken'
        updated1 = '1 tool bijgewerkt'; updatedN = '{0} tools bijgewerkt'; updated0 = 'Alles was al bijgewerkt'; none = 'Niets bijgewerkt'
        rest = '{0} al bij, {1} overgeslagen'
        again = 'Opnieuw'; stop = 'Stoppen'; stopping = 'Laatste mappen afmaken'; stopped = 'Gestopt: {0} van {1} mappen bekeken'
        folder = 'Andere map'; shortcut = 'Snelkoppeling op bureaublad'; made = 'Snelkoppeling gemaakt'; failed = 'Snelkoppeling maken is niet gelukt'
        open = 'Map openen'; other = 'English'; feedback = 'Feedback'; feedbackTip = 'Opent een bericht op GitHub met alleen de naam en versie van dit programma en de taal ingevuld. Je leest het na en verstuurt het zelf.'
        feedbackBody = "**Wat gaat er mis, of wat mis je?**`n`n`n`n_Iedereen kan dit lezen. Zet er geen gegevens van jezelf of anderen in._`n`n---`n"
        partSkipped = 'Overgeslagen, er is niets aan veranderd'; partUpdated = 'Bijgewerkt'; partCurrent = 'Al bij'; partPlain = 'Mappen zonder git'
        own = '{0} (eigen wijzigingen)'; unsent = '{0} (nog niet naar GitHub gestuurd)'
        commits1 = '1 wijziging'; commitsN = '{0} wijzigingen'; more = 'en nog {0}'
        restart = 'De updater zelf is ook bijgewerkt.'; restartButton = 'Opnieuw starten'
        noGit = 'Git staat niet op deze computer. Installeer het via git-scm.com en start de updater daarna opnieuw.'
        noFolders = 'In deze map staan geen git-mappen. Kies de map waar je tools in staan.'
        pick = 'Kies de map waar je tools in staan'
        notSelf = 'Deze updater is los gedownload en werkt zichzelf niet bij. Dat doet hij wel als je hem met git clone ophaalt.'
        changed = 'Er staat iets nieuws op GitHub, maar deze map heeft eigen wijzigingen die nog niet zijn vastgelegd (aantal bestanden: {0}). Leg ze vast met een commit en probeer het opnieuw.'
        split = 'Deze map en GitHub hebben allebei eigen commits (hier {0}, op GitHub {1}). Voeg ze zelf samen.'
        blocked = 'Een nieuw bestand van GitHub heeft dezelfde naam als een eigen bestand in deze map. Hernoem of verplaats je eigen bestand.'
        hidden = 'Git negeert wijzigingen in sommige bestanden hier (assume-unchanged of skip-worktree). Werk deze map zelf bij met git pull.'
        inuse = 'In gebruik door een ander programma: {0}. Sluit dat programma en probeer het opnieuw.'
        busy = 'Er is nog een git-actie bezig of niet afgemaakt ({0}). Rond die eerst af.'
        detached = 'Er is geen branch gekozen, maar een losse commit.'
        unlinked = 'De branch {0} is niet gekoppeld aan een branch op GitHub.'
        gone = 'De branch {0} bestaat niet meer op GitHub. Schakel zelf over naar een andere branch, bijvoorbeeld main.'
        noremote = 'Deze map is niet gekoppeld aan GitHub.'
        empty = 'De repository op GitHub is nog leeg.'
        login = 'GitHub gaf geen toegang. Doe in deze map één keer git pull en meld je aan.'
        missing = 'GitHub vindt deze repository niet. Hij is verwijderd of hernoemd, of je bent aangemeld met een account dat er niet bij mag.'
        offline = 'GitHub was niet bereikbaar. Controleer je internetverbinding.'
        slow = 'GitHub deed er te lang over. Probeer het opnieuw.'
        error = 'Git gaf een fout: {0}'
    }
    en = @{
        title = 'Tool Updater'; progress = '{0} of {1} folders checked'; looking = 'Looking for folders'
        updated1 = '1 tool updated'; updatedN = '{0} tools updated'; updated0 = 'Everything was up to date'; none = 'Nothing updated'
        rest = '{0} already up to date, {1} skipped'
        again = 'Run again'; stop = 'Stop'; stopping = 'Finishing the last folders'; stopped = 'Stopped: {0} of {1} folders checked'
        folder = 'Other folder'; shortcut = 'Add desktop shortcut'; made = 'Shortcut added'; failed = 'Could not add the shortcut'
        open = 'Open folder'; other = 'Nederlands'; feedback = 'Feedback'; feedbackTip = 'Opens a message on GitHub with only the name and version of this program and the language filled in. You read it and send it yourself.'
        feedbackBody = "**What goes wrong, or what is missing?**`n`n`n`n_Everyone can read this. Do not include data about yourself or others._`n`n---`n"
        partSkipped = 'Skipped, nothing in them was changed'; partUpdated = 'Updated'; partCurrent = 'Already up to date'; partPlain = 'Folders without git'
        own = '{0} (your own changes)'; unsent = '{0} (not sent to GitHub yet)'
        commits1 = '1 change'; commitsN = '{0} changes'; more = 'and {0} more'
        restart = 'The updater itself was updated too.'; restartButton = 'Restart'
        noGit = 'Git is not installed on this computer. Install it from git-scm.com, then start the updater again.'
        noFolders = 'There are no git folders in this folder. Choose the folder that holds your tools.'
        pick = 'Choose the folder that holds your tools'
        notSelf = 'This updater was downloaded separately and does not update itself. It does when you get it with git clone.'
        changed = 'GitHub has something new, but this folder has changes of your own that are not committed (files: {0}). Commit them and run the updater again.'
        split = 'This folder and GitHub each have commits of their own ({0} here, {1} on GitHub). Merge them yourself.'
        blocked = 'A new file from GitHub has the same name as a file of your own in this folder. Rename or move your own file.'
        hidden = 'Git ignores changes in some files here (assume-unchanged or skip-worktree). Update this folder yourself with git pull.'
        inuse = 'In use by another program: {0}. Close that program and run the updater again.'
        busy = 'A git action is still running or was not finished ({0}). Finish it first.'
        detached = 'No branch is selected here, only a single commit.'
        unlinked = 'The branch {0} is not linked to a branch on GitHub.'
        gone = 'The branch {0} no longer exists on GitHub. Switch to another branch yourself, for example main.'
        noremote = 'This folder is not linked to GitHub.'
        empty = 'The repository on GitHub is still empty.'
        login = 'GitHub refused access. Run git pull in this folder once and sign in.'
        missing = 'GitHub cannot find this repository. It was deleted or renamed, or the account you are signed in with has no access.'
        offline = 'GitHub could not be reached. Check your internet connection.'
        slow = 'GitHub took too long. Run the updater again.'
        error = 'Git reported an error: {0}'
    }
}

function Get-FeedbackLink($Words, $Language) {
    $version = ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'version.txt'))).Trim()
    return 'https://github.com/svgbml/tool-updater/issues/new?body=' + [Uri]::EscapeDataString("$($Words.feedbackBody)tool-updater $version`n$Language`n")
}

function Get-Reason($Words, $Result) {
    $value = switch ($Result.State) {
        'changed' { $Result.Changed + $(if ($Result.Changed) { 0 } else { $Result.New }) }
        'split' { $Result.Ahead, $Result.Behind }
        'inuse' { $Result.Files -join ', ' }
        { $_ -in 'busy', 'error' } { ([string]$Result.Detail -split "`n")[0].Trim() }
        { $_ -in 'unlinked', 'gone' } { $Result.Branch }
        default { '' }
    }
    return $Words[$Result.State] -f @($value)
}
