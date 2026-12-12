Make sure to replace all /media/simonko/Adata/Qwen4-35B-A3B-abliterated-Mix-31G.gguf with your own path, or ask your agent to do it, same with other files like /home/simonko/strata-prep/trunk40.gguf, make sure you replace the username with yours.
Then run `prep-rdna1.sh` (It will use a lot of storage!) when its done, make sure that `start-strata-8080.sh` is on the same dir as strata, and same with `strata-qwen4-8081.json`.
Run `start-strata-8080.sh` to start strata, and the api is on 8080 (dont let 8081 confuse you).
This was made to work with intel xeon, 32gb ddr4 ram, rx 5700 xt.
If you get any bugs you can use your favorite agent to fix it, this was made in a hurry, or if you want to help, im happy for contributors
