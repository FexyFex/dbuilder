set "script_dir=%~dp0"
doskey make=%script_dir%build_win.bat
doskey debug=%script_dir%build_win.bat debug
doskey prog=%script_dir%dbuilder.exe $*
doskey vi=nvim $*
cd %script_dir%src
set PATH=%PATH%;%script_dir%tools\unix\
