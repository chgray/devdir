# Launch bash only for interactive shells
if [[ $- == *i* ]]; then
    exec bash
fi
