FROM busybox

MAINTAINER "DLang Community <community@dlang.io>"

COPY bin/dlint /dlint
RUN chmod +x /dlint

WORKDIR /src

ENTRYPOINT [ "/dlint" ]
