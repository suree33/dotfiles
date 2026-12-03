# 組み込みの la (ls -lAh) を上書き: 隠しファイル込みの一覧だけにする
function la --wraps=ls --description 'List contents of directory, including hidden files'
    ls -Ah $argv
end
