FROM registry.access.redhat.com/ubi9/nodejs-20-minimal:9.5

WORKDIR /opt/app-root/src

COPY --chown=1001:0 package.json ./
RUN npm install --omit=dev && npm cache clean --force

COPY --chown=1001:0 server.js ./

USER 1001
EXPOSE 3000

CMD ["node", "server.js"]
